import { defineConfig } from 'vite';
import fs from 'fs';
import path from 'path';
import { createRequire } from 'module';

const require = createRequire(import.meta.url);
const root = __dirname;

// Same config handling as the old webpack build: rt_* keys become the runtime config in index.html
function getConfig(config: any, isProd: boolean) {
	const c = { ...config };
	if (isProd) {
		c.rt_debug = false;
		c.rt_showFPS = false;
		c.cacheBuster = false;
		c.allowURLSearchParams = false;
	}
	const out: any = {};
	for (const key in c) {
		if (key.indexOf('rt_') == 0) out[key.replace('rt_', '')] = c[key];
	}
	out.binary = [];
	for (const res of c.resources || []) {
		const resPath = path.join(root, res);
		if (!fs.existsSync(resPath)) throw new Error('invalid filename path for resource ' + resPath);
		const name = path.basename(resPath);
		out.binary.push({ name, path: 'assets/' + name, size: fs.statSync(resPath).size });
	}
	if (out.splash) out.splash = 'assets/' + out.splash;
	if (out.start) out.start = 'assets/' + out.start;
	out.runtime = 'js/' + c.entryName + '.js';

	let code = '\nconfig = ' + JSON.stringify(out, null, 4) + ';\n';
	if (c.allowURLSearchParams) {
		code += 'const q = new URLSearchParams(location.search);\n';
		code += 'for (let key of q.keys()){ config[key] = q.get(key);};\n';
	}
	if (c.cacheBuster) {
		code += "for (let key in config.binary){ config.binary[key].path = config.binary[key].path+'?v='+Math.random();};\n";
	}
	return { config: c, code };
}

function copyDir(from: string, to: string) {
	fs.mkdirSync(to, { recursive: true });
	for (const entry of fs.readdirSync(from, { withFileTypes: true })) {
		const src = path.join(from, entry.name);
		const dst = path.join(to, entry.name);
		if (entry.isDirectory()) copyDir(src, dst);
		else fs.copyFileSync(src, dst);
	}
}

const wrapperTemplate = path.join(root, 'template', 'wrapper_template.html');

// Copies the static player files, writes the player page to bin/player.html
// and the scaling wrapper page to bin/index.html
function playerAssets(isProd: boolean) {
	return {
		name: 'testplayer-assets',
		buildStart() {
			// rebuild when static player files change in watch mode
			const config = require('./TestPlayer.config.js');
			const watched = [config.loaderTemplate, config.gameTemplate, wrapperTemplate, path.join(root, 'TestPlayer.config.js')];
			const walk = (dir: string) => {
				if (!fs.existsSync(dir)) return;
				for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
					const p = path.join(dir, e.name);
					if (e.isDirectory()) walk(p);
					else watched.push(p);
				}
			};
			// watch the folder so new files are picked up too
			this.addWatchFile(path.join(root, 'src', 'tests'));
			if (config.buildinsPath) walk(config.buildinsPath);
			for (const res of [...(config.resources || []), ...(config.assets || [])]) watched.push(path.join(root, res));
			for (const f of watched) this.addWatchFile(f);
		},
		async writeBundle() {
			const config = require('./TestPlayer.config.js');
			const bin = path.join(root, 'bin');
			if (config.buildinsPath && fs.existsSync(config.buildinsPath)) {
				copyDir(config.buildinsPath, path.join(bin, 'assets', 'builtins'));
			}
			fs.mkdirSync(path.join(bin, 'js'), { recursive: true });
			let loader: string | Buffer = fs.readFileSync(config.loaderTemplate);
			if (isProd) {
				// webpack minified copied js in production builds
				const terser = require('terser');
				const result = await terser.minify(loader.toString());
				if (result.code) loader = result.code;
			}
			fs.writeFileSync(path.join(bin, 'js', 'loader.js'), loader);
			copyDir(path.join(root, 'src', 'tests'), path.join(bin, 'tests'));
			for (const res of [...(config.resources || []), ...(config.assets || [])]) {
				const resPath = path.join(root, res);
				if (!fs.existsSync(resPath)) throw new Error('invalid filename path for resource ' + resPath);
				fs.mkdirSync(path.join(bin, 'assets'), { recursive: true });
				fs.copyFileSync(resPath, path.join(bin, 'assets', path.basename(resPath)));
			}
			const { config: c, code } = getConfig(config, isProd);
			const html = fs.readFileSync(c.gameTemplate, 'utf8')
				.replace(/INSERT_TITLE/g, c.rt_title ? c.rt_title : 'UNTITLED')
				.replace(/INSERT_SPLASHSCREEN/g, c.rt_splash ? 'assets/' + c.rt_splash : c.rt_splash)
				.replace(/INSERT_CODE/g, code);
			fs.writeFileSync(path.join(bin, 'player.html'), html);
			const wrapper = fs.readFileSync(wrapperTemplate, 'utf8')
				.replace(/INSERT_TITLE/g, c.rt_title ? c.rt_title : 'UNTITLED');
			fs.writeFileSync(path.join(bin, 'index.html'), wrapper);
		},
	};
}

export default defineConfig(({ mode }) => {
	const isProd = mode === 'production';
	return {
		// follow symlinked local @awayfl/* and @awayjs/* modules
		resolve: { preserveSymlinks: false },
		plugins: [playerAssets(isProd)],
		build: {
			outDir: path.join(root, 'bin'),
			emptyOutDir: false,
			target: 'es2015',
			sourcemap: !isProd,
			minify: isProd ? 'terser' : false,
			terserOptions: isProd ? { format: { comments: false } } : undefined,
			lib: {
				entry: path.join(root, 'src', 'TestPlayer.ts'),
				formats: ['iife'],
				name: 'TestPlayer',
				fileName: () => 'js/TestPlayer.js',
			},
			watch: null,
		},
	};
});
