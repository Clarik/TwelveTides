// Starts a game in a real Windows Chrome or Edge, closes the whole browser, opens
// it again and continues. Started by test/windows_reopen.sh, which says where the
// page is: the address matters, because browsers keep saves by address.
const { spawn } = require('child_process'), fs = require('fs'), path = require('path');
const SAVED = fs.readFileSync(path.join(__dirname, 'saved.js'), 'utf8');
const [, , exe, name, url, ending] = process.argv;
const W = 1366, H = 650, K = H / 1120, mid = W / K / 2;
const wait = ms => new Promise(r => setTimeout(r, ms));

class Browser {
	constructor() {
		this.p = spawn(exe, ['--headless=new', '--remote-debugging-pipe', '--user-data-dir=' + path.join(__dirname, 'profile-' + name),
			'--no-first-run', '--no-default-browser-check', '--disable-sync', '--mute-audio', `--window-size=${W},${H}`, 'about:blank'],
			{ stdio: ['ignore', 'ignore', 'ignore', 'pipe', 'pipe'] });
		this.gone = new Promise(r => this.p.on('exit', r));
		this.buf = ''; this.id = 0; this.waiting = {};
		this.p.stdio[3].on('error', () => {});
		this.p.stdio[4].on('error', () => {});
		this.p.stdio[4].on('data', d => {
			this.buf += d;
			let i;
			while ((i = this.buf.indexOf('\0')) >= 0) {
				const m = JSON.parse(this.buf.slice(0, i));
				this.buf = this.buf.slice(i + 1);
				if (m.id && this.waiting[m.id]) { this.waiting[m.id](m); delete this.waiting[m.id]; }
			}
		});
	}
	send(method, params = {}) {
		return new Promise((ok, no) => {
			const n = ++this.id;
			this.waiting[n] = m => m.error ? no(new Error(method + JSON.stringify(m.error))) : ok(m.result);
			this.p.stdio[3].write(JSON.stringify({ id: n, method, params, ...(this.session ? { sessionId: this.session } : {}) }) + '\0');
		});
	}
	async open(tab) {
		const page = tab ? { targetId: tab } : (await this.send('Target.getTargets')).targetInfos.find(t => t.type == 'page');
		this.session = (await this.send('Target.attachToTarget', { targetId: page.targetId, flatten: true })).sessionId;
		for (const d of ['Page', 'Runtime']) await this.send(d + '.enable');
		await this.send('Emulation.setDeviceMetricsOverride', { width: W, height: H, deviceScaleFactor: 1, mobile: false });
		const went = await this.send('Page.navigate', { url });
		if (went.errorText) throw new Error(went.errorText);
		for (let t = 0; t < 100; t++) {
			await wait(200);
			if (await this.js("location.href!=='about:blank'&&document.readyState==='complete'&&!document.getElementById('status')")) return wait(2500);
		}
		throw new Error('the page never started');
	}
	async js(c) {
		const r = await this.send('Runtime.evaluate', { expression: c, awaitPromise: true, returnByValue: true });
		if (r.exceptionDetails) throw new Error(JSON.stringify(r.exceptionDetails));
		return r.result.value;
	}
	async save() { return (await this.js(SAVED))['voyage.json']; }
	async key(k, code, n) {
		for (const type of ['keyDown', 'keyUp']) await this.send('Input.dispatchKeyEvent', { type, key: k, code, windowsVirtualKeyCode: n });
		await wait(150);
	}
	enter() { return this.key('Enter', 'Enter', 13); }
	async pic(n) { fs.writeFileSync(path.join(__dirname, `${name}-${n}.png`), Buffer.from((await this.send('Page.captureScreenshot', { format: 'png' })).data, 'base64')); }
	async close(how) {
		if (how == 'kill') this.p.kill();
		else { this.session = undefined; this.send('Browser.close').catch(() => {}); }
		await Promise.race([this.gone, wait(6000).then(() => this.p.kill())]);
		await wait(1500);
	}
}

(async () => {
	const out = { name, url, ending };
	let b;
	try {
		b = new Browser();
		if (ending == 'tabs') {
			await require('./windows_tabs.js')(b, out, { wait, W, H, K });
			throw 'done';
		}
		await b.open();
		await b.enter();          // the gold button: a new game
		await wait(700);
		await b.enter();          // the gold level: easy
		await wait(5000);
		out.started = !!await b.save();
		await b.key('1', 'Digit1', 49);
		await b.enter();
		const pressed = Date.now();   // closed in the middle of the attack, once it is stored
		let before;
		do before = await b.save(); while (!(before && before.turns_total) && Date.now() - pressed < 4000);
		out.stored_after_ms = Date.now() - pressed;
		out.turns = before && before.turns_total;
		if (ending != 'kill') await b.pic('closing');   // a kill comes at once
		await b.close(ending);
		b = new Browser();
		await b.open();
		await b.pic('reopened');
		out.kept = !!before && JSON.stringify(await b.save()) === JSON.stringify(before);
		await b.enter();          // the gold button: continue
		await wait(3000);
		await b.pic('continued');
		out.same_after_continue = !!before && JSON.stringify(await b.save()) === JSON.stringify(before);
	} catch (e) { if (e !== 'done') out.error = String(e); }
	console.log(JSON.stringify(out, null, 1));
	if (b) await b.close();
	process.exit(0);
})();
