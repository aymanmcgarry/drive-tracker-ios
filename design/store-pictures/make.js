// Puts the captions of docs/store/<page>.json on the App Store screens.
// node make.js <folder with store-*.png> <out folder> <page> [page...]   Output: 1320 x 2868, one JPG a picture.
// No phone frame: Apple's frames may not be cropped or covered, and here the screen runs off the edge and a road sign stands in front.
// Needs Playwright. The screens come from the "store" list in ci/devices.sh (UITests/StorePictures.swift).
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const root = path.join(__dirname, '../..'), fonts = root + '/Roadquilt/Resources/Fonts';
const green = '#0b7a45', blue = '#1257d6', brown = '#7a4a1d', yellow = '#ffc700';
const pictures = [
  { screen: '1-map', color: green, sign: true },
  { screen: '2-recording', color: blue },
  { screen: '3-sign', color: brown },
  { screen: '4-privacy', color: green },
  { screen: '5-share', color: blue },
  { screen: '6-poster', color: brown, paid: true },
];
// What the road sign says for the ten drives in the pictures, the same as on picture 3.
const places = { mi: [['Mount Tamalpais', 7], ['Bay Bridge', 9], ['Marin Headlands', 9], ['Bolinas', 26]], km: [['Mount Tamalpais', 12], ['Bay Bridge', 14], ['Marin Headlands', 15], ['Bolinas', 41]] };

const html = (picture, caption, screen, plan, unit) => `<meta charset="utf-8"><style>
@font-face{font-family:Sign;src:url(file://${fonts}/Overpass-ExtraBold.ttf)}
*{margin:0;box-sizing:border-box}
body{width:1320px;height:2868px;background:${yellow};font-family:Sign;color:#fff;overflow:hidden;position:relative}
.sign{background:${picture.color};border-radius:56px;padding:14px}
.sign>div{border:9px solid #fff;border-radius:44px}
#caption{position:absolute;left:80px;right:80px;top:96px;height:460px;z-index:1}
#caption>div{height:100%;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;padding:20px 50px 0}
h1{font-size:138px;line-height:1.08;font-weight:normal;letter-spacing:-.01em;text-wrap:balance}
p{font-size:52px;line-height:1;margin-top:14px}
.post{position:absolute;width:34px;background:#6b6f73}
#screen{position:absolute;left:115px;top:640px;width:1090px;border-radius:92px;overflow:hidden}
#screen img{display:block;width:100%}
#places{position:absolute;left:140px;width:1040px;bottom:126px;background:${green};box-shadow:0 24px 60px rgba(0,0,0,.35)}
#places>div{padding:34px 64px 14px;font-size:88px;line-height:1.36;white-space:nowrap}
#places div div{display:flex;justify-content:space-between}
</style>
<div class="post" style="left:330px;top:540px;height:140px"></div><div class="post" style="right:330px;top:540px;height:140px"></div>
<div id="caption" class="sign"><div><h1>${caption}</h1>${picture.paid ? `<p>${plan}</p>` : ''}</div></div>
<div id="screen"><img src="file://${screen}"></div>
${picture.sign ? `<div class="post" style="left:360px;bottom:0;height:190px"></div><div class="post" style="right:360px;bottom:0;height:190px"></div>
<div id="places" class="sign"><div>${places[unit].map(([name, miles]) => `<div><span>${name}</span><span>${miles}</span></div>`).join('')}</div></div>` : ''}`;

(async () => {
  const [source, out, ...pages] = process.argv.slice(2);
  const browser = await chromium.launch(), tab = await browser.newPage({ viewport: { width: 1320, height: 2868 } });
  for (const page of pages) {
    const words = JSON.parse(fs.readFileSync(`${root}/docs/store/${page}.json`));
    fs.mkdirSync(`${out}/${page}`, { recursive: true });
    for (const [index, picture] of pictures.entries()) {
      const unit = ['en-US', 'en-GB'].includes(page) ? 'mi' : 'km'; // a British road sign is in miles too
      const screen = path.resolve(source, `store-${picture.screen}-${unit}.png`);
      if (!fs.existsSync(screen)) { console.log('MISSING', screen); continue; }
      fs.writeFileSync('/tmp/store-picture.html', html(picture, words.captions[index], screen, words['paid note'] ?? words['plan name'], unit));
      await tab.goto('file:///tmp/store-picture.html');
      await tab.evaluate(async () => {
        await document.fonts.ready;
        const title = document.querySelector('h1'), box = title.parentElement;
        for (let size = 138; size > 80 && (box.scrollHeight > box.clientHeight || box.scrollWidth > box.clientWidth || title.offsetHeight > 310); size -= 4) title.style.fontSize = size + 'px';
      });
      await tab.screenshot({ path: `${out}/${page}/${index + 1}.jpg`, type: 'jpeg', quality: 93 });
    }
  }
  await browser.close();
})();
