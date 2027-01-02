import { ConfigManager } from "@awayjs/core";
import * as graphics from "@awayjs/graphics";

// Only for StrokeStressTest. Timing goes to the console, never to compared SWF traces.
export function setupStrokeTiming(): void {
	const query = new URLSearchParams(window.location.search);
	const swf = (query.get("swf") || "").replace(/\.swf$/, "");
	if (swf != "StrokeStressTest")
		return;

	const g: any = graphics;
	const F: any = g.GraphicsFactoryStrokes;
	const P: any = g.StrokeTessProvider;
	if (!F || !P)
		return;

	const requested = query.get("strokeTessellator");
	const supported = typeof ConfigManager.instance.get("graphics", "USE_WASM_STROKES") == "boolean";
	if (supported && (requested == "ts" || requested == "wasm"))
		ConfigManager.instance.set("graphics", "USE_WASM_STROKES", requested == "wasm");

	const timing: any = {
		supported: supported,
		requested: requested || "default",
		tessellationMs: 0,
		calls: 0,
		wasmCalls: 0,
		tsCalls: 0
	};
	window["strokeTiming"] = timing;

	const timed = ["fillLineElements", "getTriangleElements"];
	for (let i = 0; i < timed.length; i++) {
		(function (name: string) {
			const original = F[name];
			F[name] = function () {
				const start = performance.now();
				try {
					return original.apply(this, arguments);
				} finally {
					timing.tessellationMs += performance.now() - start;
					timing.calls++;
				}
			};
		})(timed[i]);
	}

	function count(target: any, name: string, key: string) {
		const original = target[name];
		if (!original)
			return;
		target[name] = function () {
			timing[key]++;
			return original.apply(this, arguments);
		};
	}
	count(P, "fillLineElements", "wasmCalls");
	count(P, "getTriangleElements", "wasmCalls");
	count(F, "fillLineElementsTS", "tsCalls");
	count(F, "getTriangleElementsTS", "tsCalls");

	window["getStrokeTiming"] = function () {
		timing.mode = timing.wasmCalls > 0 && timing.tsCalls > 0 ? "mixed" : (timing.wasmCalls > 0 ? "wasm" : "ts");
		return timing;
	};
}
