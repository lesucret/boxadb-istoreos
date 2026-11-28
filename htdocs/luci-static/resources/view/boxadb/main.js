'use strict';
'require view';
'require rpc';
'require uci';

const callServiceList = rpc.declare({
	object: 'service',
	method: 'list',
	expect: { '': {} }
});

const callServiceSet = rpc.declare({
	object: 'service',
	function: 'set',
	params: [ 'name', 'json' ],
	expect: { '': {} }
});

// Three states: running -> iframe over bridge HTTPS; disabled -> enable button;
// enabled but not running -> runtime guide (Node missing) + retry.
return view.extend({
	load() {
		return Promise.all([
			L.resolveDefault(callServiceList('boxadb'), {}),
			L.resolveDefault(uci.load('boxadb'), null),
		]);
	},

	render(data) {
		const [svc] = data;
		const port = uci.get('boxadb', 'main.port') || '8767';
		const enabled = uci.get('boxadb', 'main.enabled') === '1';
		const running = !!(svc && svc.boxadb && Object.keys(svc.boxadb.instances || {}).length);

		if (running) {
			// iframe uses the bridge HTTPS port: WebCrypto (ADB key generation) requires
			// a secure context. The self-signed exception is per host:port and can only
			// be granted in a top-level tab, hence the first-run hint below.
			const tlsPort = uci.get('boxadb', 'main.tls_port') || '8768';
			const secureUrl = 'https://%s:%s/'.format(location.hostname, tlsPort);
			const dismissed = localStorage.getItem('boxadb-cert-hint') === '1';

			const hint = E('div', { 'class': 'alert-message warning' }, [
				E('div', { 'style': 'display:flex;justify-content:space-between;align-items:center;gap:1rem' }, [
					E('span', {}, [
						'首次使用：若下方框内空白，请', ' ',
						E('a', { 'href': secureUrl, 'target': '_blank' }, '在新标签页打开加密地址'),
						'，在证书警告页点「高级 → 继续访问」一次，然后回来刷新本页面——之后框内即可长期使用。'
					]),
					E('button', {
						'class': 'cbi-button cbi-button-link',
						'style': 'flex:none;border:0;background:none;cursor:pointer;font-size:1.1rem',
						'title': _('Dismiss'),
						'click': (ev) => {
							ev.preventDefault();
							localStorage.setItem('boxadb-cert-hint', '1');
							const h = ev.target.closest('.alert-message');
							if (h) h.remove();
						}
					}, '×')
				])
			]);

			return E('div', { 'class': 'cbi-section' }, [
				E('h2', {}, 'boxadb'),
				dismissed ? '' : hint,
				E('iframe', {
					'src': secureUrl,
					'style': 'width:100%;height:640px;border:1px solid var(--border-color, #ccc);border-radius:4px;'
				})
			]);
		}

		if (!enabled) {
			return E('div', { 'class': 'cbi-section' }, [
				E('h2', {}, 'boxadb'),
				E('div', { 'class': 'alert-message warning' }, '服务未启用。'),
				E('button', {
					'class': 'cbi-button cbi-button-positive',
					'click': (ev) => {
						ev.target.disabled = true;
						uci.set('boxadb', 'main.enabled', '1');
						return uci.commit('boxadb')
							.then(() => callServiceSet('boxadb', { restart: true }))
							.then(() => location.reload())
							.catch(() => location.reload());
					}
				}, '启用并启动服务')
			]);
		}

		return E('div', { 'class': 'cbi-section' }, [
			E('h2', {}, 'boxadb'),
			E('div', { 'class': 'alert-message warning' },
				'服务未能启动：Android 无线配对需要 Node.js 24 运行时环境。'),
			E('p', {}, '安装步骤：'),
			E('ol', { 'style': 'margin-left:1.5rem' }, [
				E('li', {}, [
					'在 iStore 商店安装「运行时环境」：', ' ',
					E('a', { 'href': L.url('admin/services/istore') }, '前往商店'), ' ',
					E('span', { 'class': 'small' },
						['（或复制：',
							E('code', { 'class': 'fake-button', 'tabindex': '0',
								'click': () => {
									navigator.clipboard.writeText('is-opkg install app-meta-mise')
										.then(() => alert('已复制'));
								} }, 'is-opkg install app-meta-mise'),
							'）'])
				]),
				E('li', {}, '在「运行时环境」页面：设置存储位置，然后添加一个 Node.js 24 环境。'),
				E('li', {}, '装好后点击下方按钮重试启动。')
			]),
			E('button', {
				'class': 'cbi-button',
				'click': (ev) => {
					ev.target.disabled = true;
					return callServiceSet('boxadb', { restart: true })
						.then(() => location.reload())
						.catch(() => location.reload());
				}
			}, '重试启动')
		]);
	}
});
