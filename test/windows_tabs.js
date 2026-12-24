// Opens the page twice in one real Windows Chrome or Edge. The second tab plays; does
// using the first one harm its game? Started by: windows_reopen.sh chrome tabs
module.exports = async (b, out, { wait, W, H, K }) => {
	const click = async (x, y) => {
		for (const [type, buttons] of [['mouseMoved', 0], ['mousePressed', 1], ['mouseReleased', 0]])
			await b.send('Input.dispatchMouseEvent', { type, x, y, button: type == 'mouseMoved' ? 'none' : 'left', buttons, clickCount: type == 'mouseMoved' ? 0 : 1 });
	};
	const show = async tab => { b.session = undefined; await b.send('Target.activateTarget', { targetId: tab.id }); b.session = tab.session; await wait(400); };
	await b.open();
	const s1 = b.session;
	b.session = undefined;
	const first = { id: (await b.send('Target.getTargets')).targetInfos.find(t => t.type == 'page').targetId, session: s1 };
	const made = (await b.send('Target.createTarget', { url: 'about:blank' })).targetId;
	const second = { id: made, session: undefined };
	await b.open(made);
	second.session = b.session;
	await b.enter(); await wait(700); await b.enter(); await wait(5000);
	await b.key('1', 'Digit1', 49); await b.enter(); await wait(4500);
	const game = JSON.stringify(await b.save());
	out.played = !!game && JSON.parse(game).turns_total == 1;
	await show(first);
	await b.pic('first-tab');
	const says = () => b.js("(document.getElementById('notice')||{}).hidden === false ? document.getElementById('notice').innerText : 'the game'");
	out.first_tab_says = await says();
	if (out.first_tab_says === 'the game') {
		// Both play: changing a setting in the first tab writes all its old files
		await click(258, 594); await wait(700);
		await click(W / 2, 400); await wait(600);
		await b.pic('first-tab-settings');
		await b.key('Escape', 'Escape', 27); await wait(1500);
		await show(second);
		out.game_survives = JSON.stringify(await b.save()) === game;
	} else {
		await show(second);
		out.game_survives = JSON.stringify(await b.save()) === game;
		out.second_tab_plays = await says() === 'the game';
		// Taking the game back to the first tab, with a real click
		await show(first);
		const [x, y] = await b.js("(r => [r.x + r.width / 2, r.y + r.height / 2])(document.getElementById('here').getBoundingClientRect())");
		await click(x, y); await wait(7000);
		await b.enter(); await wait(3000);
		await b.pic('taken-back');
		out.taken_back = await says() === 'the game' && JSON.stringify(await b.save()) === game;
		await b.enter(); await wait(1200); await b.enter(); await wait(4500);   // pick for me, discard
		const later = JSON.stringify(await b.save());
		out.played_on = later !== game;
		await show(second); await wait(800);
		out.second_tab_says = await says();
		await b.pic('second-tab-aside');
		await show(first);
		out.later_game_survives = JSON.stringify(await b.save()) === later;
	}
	b.session = first.session;
};
