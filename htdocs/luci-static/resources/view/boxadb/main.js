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

// iStore 商店的 LuCI 路径（真机确认）
const ISTORE_URL = 'admin/store/pages/store';

function copyCmd() {
	return E('code', {
		'class': 'fake-button', 'tabindex': '0',
		'click': () => navigator.clipboard.writeText('is-opkg install app-meta-mise').then(() => alert('已复制'))
	}, 'is-opkg install app-meta-mise');
}

// 三态：running -> iframe；未启用 / 已启用但没跑起来 -> 都渲染运行时环境引导
return view.extend({
	load() {
		return Promise.all([
			L.resolveDefault(callServiceList('boxadb'), {}),
			L.resolveDefault(uci.load('boxadb'), null),
		]);
	},

	// 运行时环境引导：一键跳转 iStore 商店 + 三步，未启用态与启用未运行态共用
	runtimeGuide() {
		return [
			E('p', {}, [
				'先到 iStore 商店安装「运行时环境」：', ' ',
				E('a', {
					'class': 'cbi-button cbi-button-action',
					'href': L.url(ISTORE_URL), 'target': '_blank', 'rel': 'noopener'
				}, '前往 iStore 商店')
			]),
			E('ol', { 'style': 'margin-left:1.5rem' }, [
				E('li', {}, ['安装「运行时环境」（或复制命令：', copyCmd(), '）']),
				E('li', {}, '打开「运行时环境」→ 设置存储位置 → 添加一个 Node.js 24 环境'),
				E('li', {}, '装好后回到本页继续')
			])
		];
	},

	render(data) {
		const [svc] = data;
		const enabled = uci.get('boxadb', 'main.enabled') === '1';
		const running = !!(svc && svc.boxadb && Object.keys(svc.boxadb.instances || {}).length);

		if (running) {
			// iframe 走桥的 https：WebCrypto 生成 ADB 密钥要求 secure context；
			// 自签例外按 host:port 记，只能在顶层标签点，故有首次提示
			const tlsPort = uci.get('boxadb', 'main.tls_port') || '8768';
			const secureUrl = 'https://%s:%s/'.format(location.hostname, tlsPort);
			const dismissed = localStorage.getItem('boxadb-cert-hint') === '1';

			const hint = E('div', { 'class': 'alert-message warning' },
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
				]));

			return E('div', { 'class': 'cbi-section' }, [
				E('h2', {}, '盒子助手'),
				dismissed ? '' : hint,
				E('iframe', {
					'src': secureUrl,
					'style': 'width:100%;height:640px;border:1px solid var(--border-color, #ccc);border-radius:4px;'
				})
			]);
		}

		if (!enabled) {
			return E('div', { 'class': 'cbi-section' }, [
				E('h2', {}, '盒子助手'),
				E('div', { 'class': 'alert-message warning' },
					'首次使用：Android 无线配对需要 Node.js 24 运行时环境。若尚未安装，先按下面步骤准备，再启用服务。'),
				...this.runtimeGuide(),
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
			E('h2', {}, '盒子助手'),
			E('div', { 'class': 'alert-message warning' },
				'服务已启用但未能启动，通常是还没安装 Node.js 24 运行时环境。'),
			...this.runtimeGuide(),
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
