// linux (CI / headless boxes) needs a sandbox-free chrome with software WebGL
const linuxArgs = process.platform === 'linux' ? [
    '--no-sandbox',
    '--use-angle=swiftshader',
    '--enable-unsafe-swiftshader',
    '--enable-webgl',
    '--ignore-gpu-blocklist',
] : [];

module.exports = {
    launch: {
        // HEADLESS=false shows the browser
        headless: process.env.HEADLESS !== 'false',
        defaultViewport: null,
        args: [
            '--window-size=1920,1080',
            ...linuxArgs,
        ],
    },
    // starts the viewer, or uses the one already running for the UI
    server: {
        command: 'node ./viewer.js',
        port: Number(process.env.PORT) || 8080,
        launchTimeout: 30000,
        usedPortAction: 'ignore',
    },
}
