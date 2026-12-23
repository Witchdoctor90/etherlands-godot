"""Turns the design screens (tools/design/*.html) into ui/design/*.json for the game.

Chrome lays the screens out; every visible box, picture and line of text is saved
with its computed style, so the game draws exactly what the design shows.
Run: python3 -I tools/bake_ui.py
"""
import asyncio, glob, json, os, re
from playwright.async_api import async_playwright

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAMES = ('sword axe bow staff shield dagger hammer gun bomb boots helm armor ring amulet book scroll potion flask heart bolt '
         'fire snow leaf skull star crown key lock chest coin gem map compass home bag gear volume mute play pause ff check '
         'cross info warn ask plus minus up down left right search trash trophy target clock eye hand rune dice bell mail '
         'flag unlock refresh poison shieldp speed').split()
CSS = open(f'{ROOT}/tools/design/chunk.css').read() + ''.join(
    f'.i-{n}{{background-position:-{i % 10 * 36}px -{i // 10 * 36}px}}.s.i-{n}{{background-position:-{i % 10 * 24}px -{i // 10 * 24}px}}'
    for i, n in enumerate(NAMES))
FONTS = ''.join(
    f"@font-face{{font-family:'{family}';font-weight:{weight};src:url(https://d.test/font/{name}) format('woff2')}}"
    for family, name, weight in [('Pixelify Sans', 'pixelify-sans-latin-400-normal.woff2', 400),
                                 ('Pixelify Sans', 'pixelify-sans-latin-700-normal.woff2', 700),
                                 ('Press Start 2P', 'press-start-2p-latin-400-normal.woff2', 400)])

WALK = r'''() => {
const R = v => Math.round(v * 100) / 100;
const rect = r => [R(r.x), R(r.y), R(r.width), R(r.height)];
const clear = c => c === 'rgba(0, 0, 0, 0)' || c === 'transparent';
function style(s, out) {
  if (!clear(s.backgroundColor)) out.bg = s.backgroundColor;
  if (s.backgroundImage !== 'none') {
    const url = s.backgroundImage.match(/_blob\/([0-9a-f]{8})/);
    if (url) out.tile = [url[1], s.backgroundPosition, s.backgroundSize, s.backgroundRepeat];
    else out.grad = s.backgroundImage;
  }
  if (s.boxShadow !== 'none') out.sh = s.boxShadow;
  if (s.filter !== 'none') out.filter = s.filter;
  if (parseFloat(s.borderTopWidth) > 0 && s.borderTopStyle !== 'none') out.top = [parseFloat(s.borderTopWidth), s.borderTopColor];
}
function texts(node, parent, out) {
  const s = getComputedStyle(parent), range = document.createRange(), lines = [];
  const value = node.textContent;
  for (const m of value.matchAll(/\S+/g)) {
    range.setStart(node, m.index); range.setEnd(node, m.index + m[0].length);
    const r = range.getBoundingClientRect();
    let line = lines.find(l => Math.abs(l.y - r.y) < 2);
    if (!line) lines.push(line = {y: r.y, x: r.x, right: r.right, h: r.height, words: []});
    line.words.push(m[0]); line.right = r.right;
  }
  for (const l of lines) {
    const t = {s: l.words.join(' '), r: [R(l.x), R(l.y), R(l.right - l.x), R(l.h)], c: s.color,
      f: s.fontFamily.includes('Press') ? 'h' : (+s.fontWeight >= 600 ? 'b' : 'r'), px: parseFloat(s.fontSize)};
    if (s.textTransform === 'uppercase') t.s = t.s.toUpperCase();
    if (s.letterSpacing !== 'normal') t.ls = parseFloat(s.letterSpacing);
    if (s.textShadow !== 'none') t.sh = s.textShadow;
    if (s.textDecorationLine.includes('line-through')) t.strike = true;
    out.push(t);
  }
}
function walk(el) {
  const s = getComputedStyle(el);
  if (s.display === 'none' || s.visibility === 'hidden') return null;
  const out = {r: rect(el.getBoundingClientRect()), tag: el.tagName.toLowerCase()};
  const cls = el.getAttribute('class'); if (cls) out.cls = cls;
  const href = el.getAttribute('href'); if (href && out.tag === 'a') out.href = href.replace('.dc.html', '');
  const label = el.getAttribute('aria-label'); if (label) out.label = label;
  if (+s.opacity < 1) out.op = +s.opacity;
  if (out.tag === 'img') {
    const blob = (el.getAttribute('src') || '').match(/_blob\/([0-9a-f]{8})/);
    if (blob) out.img = blob[1];
    const m = s.transform.match(/matrix\(([-\d.]+)/); if (m && +m[1] < 0) out.flip = true;
    if (s.filter !== 'none') out.filter = s.filter;
    return out;
  }
  if (out.tag === 'input') {
    out.type = el.type; out.value = el.type === 'range' ? (el.value - el.min) / ((el.max || 100) - el.min) : el.checked;
    return out;
  }
  style(s, out);
  if (el.matches('.bar > i')) out.fill = true;
  for (const node of el.childNodes) {
    if (node.nodeType === 3 && node.textContent.trim()) texts(node, el, out.t ||= []);
    else if (node.nodeType === 1) { const kid = walk(node); if (kid) (out.kids ||= []).push(kid); }
  }
  return out;
}
return walk(document.querySelector('x-dc .ui'));
}'''


# Design page -> screen id used by the game.
IDS = {'MainMenu': 'Main', 'ConfirmLearnTalent': 'UpgradeConfirm', 'HeroLevelUp': 'LevelUp', 'MenuCollection': 'Collection',
       'MenuAchievements': 'Achievements', 'ToastAchievementUnlocked': 'AchievementToast', 'MenuProfile': 'Profile',
       'MenuLeaderboard': 'Leaderboard', 'MenuDailyQuests': 'DailyQuests', 'MenuDailyLogin': 'DailyLogin',
       'MenuSeasonPass': 'SeasonPass', 'MenuDailyDeal': 'DailyDeal', 'MenuMailbox': 'Mailbox', 'RateTheGame': 'RateGame',
       'MenuShopGems': 'GemStore', 'MerchantItemBought': 'MerchantBought', 'ErrorConnectionLost': 'ConnectionLost', 'ErrorNotEnoughCoins': 'NotEnoughCoins',
       'ConfirmLeaveRun': 'ConfirmQuit', 'MerchantGreeting': 'MerchantGreet', 'MerchantInspectItem': 'MerchantItem',
       'MerchantNotEnoughCoins': 'MerchantBroke', 'SmithWeaponUpgraded': 'SmithDone', 'OracleChooseABlessing': 'Oracle',
       'BossReward': 'Boon',
       'CaptiveRescue': 'Captive', 'RunReviveOffer': 'ReviveOffer', 'RunRewardChest': 'RunChest',
       'RunNewRecord': 'NewRecord'}


def page_html(path):
    html = open(path).read()
    html = re.sub(r'<link [^>]*>', '', html)
    html = re.sub(r'<script.*?</script>', '', html, flags=re.S)
    return html.replace('</head>', f'<style>{FONTS}{CSS} body{{margin:0}} helmet{{display:none}} x-dc{{display:block}}</style></head>')


async def serve(route):
    url = route.request.url
    if '/_blob/' in url:
        return await route.fulfill(path=f"{ROOT}/assets/design/{url.split('/_blob/')[1][:8]}.png", content_type='image/png')
    if '/font/' in url:
        return await route.fulfill(path=f"{ROOT}/assets/fonts/{url.split('/font/')[1]}", content_type='font/woff2')
    if '/page/' in url:
        return await route.fulfill(body=page_html(f"{ROOT}/tools/design/{url.split('/page/')[1]}"), content_type='text/html')
    await route.abort()


async def main():
    async with async_playwright() as p:
        browser = await p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--no-sandbox'])
        page = await browser.new_page(viewport={'width': 844, 'height': 390})
        await page.route('**/*', serve)
        for path in sorted(glob.glob(f'{ROOT}/tools/design/*.html')):
            # Component sheets of the UI kit are not screens of the game, and the
            # "items found" page was dropped: it only repeated the reward chest.
            if os.path.basename(path).startswith(('Kit', 'Hud', 'RunItemsFound')):
                continue
            name = os.path.basename(path)[:-5]
            await page.goto(f'https://d.test/page/{name}.html')
            await page.evaluate('document.fonts.ready')
            await page.wait_for_timeout(50)
            tree = await page.evaluate(WALK)
            with open(f'{ROOT}/ui/design/{IDS.get(name, name)}.json', 'w') as out:
                json.dump(tree, out, separators=(',', ':'))
        await browser.close()

asyncio.run(main())
