package {
	import flash.display.BitmapData;
	import flash.display.CapsStyle;
	import flash.display.Graphics;
	import flash.display.JointStyle;
	import flash.display.LineScaleMode;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.geom.Rectangle;

	/**
	 * Stroke tessellation stress test.
	 *
	 * 9 x 8 cells: each column is one combination of cap and joint, and rows
	 * cycle through the four LineScaleMode values on scaled parents.
	 * After two frames (which give WASM time to load), all shapes are cleared
	 * and rebuilt several times per frame over several frames.
	 * Only deterministic shape data is traced; scripts/bench-strokes.js measures time.
	 */
	[SWF(width="720", height="480", frameRate="24", backgroundColor="#FFFFFF")]
	public class StrokeStressTest extends Sprite {
		private static const COLS:int = 9;
		private static const ROWS:int = 8;
		private static const CW:Number = 80;
		private static const CH:Number = 60;
		private static const FRAMES:int = 4;
		private static const REBUILDS:int = 3;
		private static const STROKES:int = 2;
		private static const SEGMENTS:int = 16;

		private static const CAPS:Array = [CapsStyle.NONE, CapsStyle.ROUND, CapsStyle.SQUARE];
		private static const JOINTS:Array = [JointStyle.MITER, JointStyle.ROUND, JointStyle.BEVEL];
		private static const MODES:Array = [LineScaleMode.NORMAL, LineScaleMode.NONE, LineScaleMode.HORIZONTAL, LineScaleMode.VERTICAL];
		private static const WIDTHS:Array = [0, 0.5, 1, 1.5, 2, 3, 4, 6];
		private static const COLORS:Array = [0xC83C3C, 0x2850C8, 0x208C50, 0x8C3CA0, 0xC87814, 0x14788C];

		private var shapes:Array = [];
		private var owners:Array = [];
		private var ticks:int = 0;
		private var drawnFrames:int = 0;
		private var seed:Number = 12345;

		public function StrokeStressTest() {
			stage.quality = "low";
			for (var row:int = 0; row < ROWS; row++) {
				for (var col:int = 0; col < COLS; col++) {
					var owner:Sprite = new Sprite();
					owner.x = col * CW;
					owner.y = row * CH;
					if (row >= 4) {
						owner.scaleX = 2;
						owner.scaleY = 1.5;
					}
					var s:Shape = new Shape();
					owner.addChild(s);
					addChild(owner);
					shapes.push(s);
					owners.push(owner);
				}
			}
			addEventListener(Event.ENTER_FRAME, onFrame);
		}

		private function rand():Number {
			seed = (seed * 16807) % 2147483647;
			return seed / 2147483647;
		}

		private function onFrame(e:Event):void {
			ticks++;
			if (ticks <= 2)
				return;
			for (var r:int = 0; r < REBUILDS; r++)
				rebuild(drawnFrames * REBUILDS + r);
			drawnFrames++;
			if (drawnFrames == FRAMES) {
				removeEventListener(Event.ENTER_FRAME, onFrame);
				report();
			}
		}

		private function rebuild(iteration:int):void {
			seed = 12345 + iteration;
			for (var i:int = 0; i < shapes.length; i++) {
				var s:Shape = shapes[i] as Shape;
				var owner:Sprite = owners[i] as Sprite;
				var sx:Number = owner.scaleX;
				var sy:Number = owner.scaleY;
				var g:Graphics = s.graphics;
				var col:int = i % COLS;
				var row:int = int(i / COLS);
				g.clear();
				for (var k:int = 0; k < STROKES; k++) {
					var n:int = i + k * 3 + iteration;
					// Divide by the larger scale so thick scaled strokes stay inside the cell.
					var width:Number = WIDTHS[n % WIDTHS.length] / Math.max(sx, sy);
					g.lineStyle(width, COLORS[n % COLORS.length], 1, false,
						MODES[row % MODES.length], CAPS[col % 3], JOINTS[int(col / 3)], 2 + (n % 5));

					var x:Number = 12 + rand() * 56;
					var y:Number = 12 + rand() * 36;
					var startX:Number = x;
					var startY:Number = y;
					g.moveTo(x / sx, y / sy);
					for (var j:int = 0; j < SEGMENTS; j++) {
						var nx:Number = 12 + rand() * 56;
						var ny:Number = 12 + rand() * 36;
						var kind:int = (j + i) % 4;
						if (kind == 0 || kind == 3) {
							g.lineTo(nx / sx, ny / sy);
						} else if (kind == 1) {
							g.curveTo((12 + rand() * 56) / sx, (12 + rand() * 36) / sy, nx / sx, ny / sy);
						} else {
							g.cubicCurveTo((12 + rand() * 56) / sx, (12 + rand() * 36) / sy,
								(12 + rand() * 56) / sx, (12 + rand() * 36) / sy, nx / sx, ny / sy);
						}
						x = nx;
						y = ny;
					}
					if ((i + k) % 3 == 0)
						g.lineTo(startX / sx, startY / sy);
					// Flush now so every rebuild tessellates, not only the last one of the frame.
					g.endFill();
				}
			}
		}

		private function report():void {
			trace("StrokeStressTest: " + drawnFrames + " frames, " + (drawnFrames * REBUILDS) + " rebuilds, "
				+ shapes.length + " shapes, " + (shapes.length * STROKES * drawnFrames * REBUILDS) + " strokes");
			var bd:BitmapData = new BitmapData(720, 480, true, 0);
			bd.draw(this);
			var iteration:int = FRAMES * REBUILDS - 1;
			for (var row:int = 0; row < ROWS; row++) {
				var inside:int = 0;
				var drawn:Array = [];
				for (var col:int = 0; col < COLS; col++) {
					var i:int = row * COLS + col;
					var s:Shape = shapes[i] as Shape;
					var b:Rectangle = s.getRect(this);
					if (b.width > 0 && b.height > 0 && b.left >= col * CW && b.top >= row * CH
						&& b.right <= (col + 1) * CW && b.bottom <= (row + 1) * CH)
						inside++;

					var pixels:int = 0;
					var c0:Boolean = false;
					var c1:Boolean = false;
					var color0:uint = COLORS[(i + iteration) % COLORS.length];
					var color1:uint = COLORS[(i + 3 + iteration) % COLORS.length];
					for (var y:int = 0; y < 60; y++) {
						for (var x:int = 0; x < 80; x++) {
							var pix:uint = bd.getPixel32(col * 80 + x, row * 60 + y);
							if ((pix >>> 24) > 0) {
								pixels++;
								if (nearColor(pix, color0)) c0 = true;
								if (nearColor(pix, color1)) c1 = true;
							}
						}
					}
					drawn.push((pixels > 0 ? "p" : "-") + (c0 ? "a" : "-") + (c1 ? "b" : "-"));
				}
				trace("row " + row + " " + MODES[row % MODES.length] + ": " + inside + "/" + COLS
					+ " inside; rendered " + drawn.join(" "));
			}
			bd.dispose();
		}

		private function nearColor(pix:uint, color:uint):Boolean {
			var r:int = ((pix >> 16) & 255) - ((color >> 16) & 255);
			var g:int = ((pix >> 8) & 255) - ((color >> 8) & 255);
			var b:int = (pix & 255) - (color & 255);
			return Math.abs(r) <= 2 && Math.abs(g) <= 2 && Math.abs(b) <= 2;
		}
	}
}
