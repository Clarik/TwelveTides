// Plays build/pc/index.html in the real Windows Chrome or Edge, hidden, with a
// profile of its own, and times every frame. Started by test/windows_browser.sh.
const { spawn } = require('child_process'), fs = require('fs'), path = require('path');
const LISTEN = fs.readFileSync(path.join(__dirname, 'listen.js'), 'utf8');
const SAVED = fs.readFileSync(path.join(__dirname, 'saved.js'), 'utf8');
const [, , exe, name] = process.argv;
const W = 1920, H = 950, K = H / 1120, mid = W / K / 2;
const p = spawn(exe, ['--headless=new', '--remote-debugging-pipe', '--user-data-dir=' + path.join(__dirname, 'profile-' + name),
	'--no-first-run', '--no-default-browser-check', '--disable-sync', '--mute-audio',
	'--autoplay-policy=document-user-activation-required', `--window-size=${W},${H}`, 'about:blank'],
	{ stdio: ['ignore', 'ignore', 'ignore', 'pipe', 'pipe'] });
let buf = '', id = 0, session;
const waiting = {}, events = [];
p.stdio[4].on('data', d => {
	buf += d;
	let i;
	while ((i = buf.indexOf('\0')) >= 0) {
		const m = JSON.parse(buf.slice(0, i));
		buf = buf.slice(i + 1);
		if (m.id && waiting[m.id]) { waiting[m.id](m); delete waiting[m.id]; } else events.push(m);
	}
});
const send = (method, params = {}) => new Promise((ok, no) => {
	const n = ++id;
	waiting[n] = m => m.error ? no(new Error(method + JSON.stringify(m.error))) : ok(m.result);
	p.stdio[3].write(JSON.stringify({ id: n, method, params, ...(session ? { sessionId: session } : {}) }) + '\0');
});
const wait = ms => new Promise(r => setTimeout(r, ms));
const js = async c => {
	const r = await send('Runtime.evaluate', { expression: c, awaitPromise: true, returnByValue: true });
	if (r.exceptionDetails) throw new Error(JSON.stringify(r.exceptionDetails));
	return r.result.value;
};
const click = async (x, y) => {
	for (const [type, buttons] of [['mouseMoved', 0], ['mousePressed', 1], ['mouseReleased', 0]]) {
		await send('Input.dispatchMouseEvent', { type, x: x * K, y: y * K, button: type == 'mouseMoved' ? 'none' : 'left', buttons, clickCount: type == 'mouseMoved' ? 0 : 1 });
		await wait(70);
	}
};
const key = async (k, code, n) => {
	for (const type of ['keyDown', 'keyUp']) await send('Input.dispatchKeyEvent', { type, key: k, code, windowsVirtualKeyCode: n });
	await wait(120);
};
const pic = async n => fs.writeFileSync(path.join(__dirname, `${name}-${n}.png`), Buffer.from((await send('Page.captureScreenshot', { format: 'png' })).data, 'base64'));
const url = 'file:///' + path.join(__dirname, 'index.html').replace(/\\/g, '/');
const load = async () => {
	const t = Date.now();
	await send('Page.navigate', { url });
	while (Date.now() - t < 25000) {
		await wait(150);
		if (await js("document.readyState==='complete'&&!document.getElementById('status')")) return Date.now() - t;
	}
	return -1;
};
const save = async () => (await js(SAVED))['voyage.json'];
const START = "window.gaps=[];window.timing=true;(function(){let a=performance.now();requestAnimationFrame(function f(t){gaps.push(t-a);a=t;timing&&requestAnimationFrame(f)})})()";
const timed = async (what, how) => {
	await js(START);
	await how();
	const all = (await js('timing=false;gaps')).slice(2);
	let clock = 0;
	const slow = all.map(x => [Math.round(clock += x), Math.round(x)]).filter(x => x[1] > 30).map(x => `${x[1]} ms at ${x[0]}`);
	const g = all.slice().sort((a, b) => a - b);
	const at = q => +g[Math.floor((g.length - 1) * q)].toFixed(1);
	return { what, frames: g.length, fps: Math.round(1000 * g.length / g.reduce((a, b) => a + b, 0)), usual: at(0.5), 'slowest 1%': at(0.99), worst: at(1), slow: slow.join(', ') };
};
(async () => {
	const out = { name };
	try {
		session = (await send('Target.attachToTarget', { targetId: (await send('Target.getTargets')).targetInfos.find(t => t.type == 'page').targetId, flatten: true })).sessionId;
		for (const d of ['Page', 'Runtime', 'Network', 'Log']) await send(d + '.enable');
		await send('Emulation.setDeviceMetricsOverride', { width: W, height: H, deviceScaleFactor: 1, mobile: false });
		await send('Page.addScriptToEvaluateOnNewDocument', { source: LISTEN });
		out.openedMs = await load();
		out.gpu = await js("(()=>{const g=document.createElement('canvas').getContext('webgl2');const e=g.getExtension('WEBGL_debug_renderer_info');return e?g.getParameter(e.UNMASKED_RENDERER_WEBGL):'?'})()");
		await wait(3000);
		await pic('menu');
		out.timing = [await timed('menu', () => wait(1500))];
		out.canvas = await js("document.getElementById('canvas').width+'x'+document.getElementById('canvas').height");
		await click(438, 674);   // New game
		await wait(700);
		let l = 0;
		for (let i = 0; i < 6; i++) { await wait(120); l = Math.max(l, await js('loudness()')); }
		out.music = +l.toFixed(4);
		out.timing.push(await timed('opening a voyage', async () => { await click(mid, 542); await wait(4000); }));
		await pic('table');
		let s = await save();
		out.started = !!s && s.difficulty === 0;
		// Attack with the first card by keyboard, let the game pick the discards
		out.timing.push(await timed('three turns', async () => {
			for (let turn = 0; turn < 3 && s; turn++) {
				await key('1', 'Digit1', 49);
				await key('Enter', 'Enter', 13);
				await wait(3800);
				s = await save();
				if (s && s.phase == 1) {
					await key('Enter', 'Enter', 13);
					await wait(550);
					await key('Enter', 'Enter', 13);
					await wait(2600);
				}
				s = await save();
			}
		}));
		out.turns = s ? s.turns_total : 'voyage over';
		await pic('later');
		if (s && s.phase == 0) {   // pictures of a blow, outside the timing
			await key('1', 'Digit1', 49);
			await key('Enter', 'Enter', 13);
			await wait(650);
			await pic('attack');
			await wait(3500);
			s = await save();
		}
		out.reopenedMs = await load();
		await wait(1500);
		out.kept = JSON.stringify(await save()) === JSON.stringify(s);
		out.troubles = await js('troubles');
		out.outside = events.filter(e => e.method == 'Network.requestWillBeSent').map(e => e.params.request.url.slice(0, 80)).filter(u => !/^(data|blob|about):/.test(u) && u !== url.slice(0, 80));
		out.logged = events.filter(e => e.method == 'Log.entryAdded' && e.params.entry.level == 'error').map(e => e.params.entry.text);
	} catch (e) { out.error = String(e); }
	console.log(JSON.stringify(out, null, 1));
	session = undefined;
	send('Browser.close').catch(() => {});
	await wait(2000);
	p.kill();
	process.exit(0);
})();
