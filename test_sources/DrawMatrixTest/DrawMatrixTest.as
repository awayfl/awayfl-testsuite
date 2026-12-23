package {
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.filters.GlowFilter;
	import flash.geom.Matrix;

	/**
	 * Tests BitmapData.draw(displayObject, matrix) across plain, filtered child,
	 * cacheAsBitmap, and cached child subjects with identity, translate, scale,
	 * and rotate+translate matrices. Traces sampled pixel values.
	 */
	[SWF(width="560", height="420", frameRate="24", backgroundColor="#FFFFFF")]
	public class DrawMatrixTest extends GridTestBase {
		public function DrawMatrixTest() {
			super();
		}

		private function makeSubject(kind:int):Sprite {
			var s:Sprite = new Sprite();
			s.graphics.beginFill(0xFF0000);
			s.graphics.drawRect(0, 0, 30, 30);
			s.graphics.endFill();
			var c:Shape = new Shape();
			c.graphics.beginFill(0x0000FF);
			c.graphics.drawCircle(0, 0, 8);
			c.graphics.endFill();
			c.x = 30;
			c.y = 30;
			s.addChild(c);
			if (kind == 1) c.filters = [new GlowFilter(0x00FF00, 1, 6, 6, 4)];
			if (kind == 2) s.cacheAsBitmap = true;
			if (kind == 3) c.cacheAsBitmap = true;
			return s;
		}

		private function cell(bmd:BitmapData, col:int, row:int, label:String):void {
			var x:Number = 20 + col * 110;
			var y:Number = 36 + row * 92;
			outline(this, x - 1, y - 1, bmd.width + 1, bmd.height + 1, 0x000000);
			var b:Bitmap = new Bitmap(bmd);
			b.x = x;
			b.y = y;
			addChild(b);
			labelAt(this, x, y + bmd.height + 2, label, 0x222222, 10);
		}

		private function probe(bmd:BitmapData, label:String):void {
			var out:String = "DRAWTEST " + label + ":";
			var pts:Array = [[5, 5], [25, 25], [30, 30], [45, 45], [60, 60], [70, 20], [75, 75]];
			for each (var p:Array in pts) {
				out += " (" + p[0] + "," + p[1] + ")=" + bmd.getPixel32(p[0], p[1]).toString(16);
			}
			trace(out);
		}

		override protected function setup():void {
			initGrid(1, 1, 560, 420, 0xFFFFFF);
			labelAt(this, 20, 10, "BitmapData.draw(displayObject, matrix) test", 0x000000, 13);
			var tags:Array = ["", "childGlow ", "cab ", "childCab "];
			for (var row:int = 0; row < 4; row++) {
				var subj:Sprite = makeSubject(row);
				subj.x = 470;
				subj.y = 35 + row * 90;
				subj.rotation = 10;
				addChild(subj);
				var tag:String = tags[row];
				var m:Matrix;

				var b0:BitmapData = new BitmapData(80, 80, true, 0);
				b0.draw(subj);
				cell(b0, 0, row, tag + "none");
				probe(b0, tag + "none");

				var b1:BitmapData = new BitmapData(80, 80, true, 0);
				m = new Matrix();
				m.translate(20, 20);
				b1.draw(subj, m);
				cell(b1, 1, row, tag + "tr 20,20");
				probe(b1, tag + "translate");

				var b2:BitmapData = new BitmapData(80, 80, true, 0);
				m = new Matrix();
				m.scale(2, 2);
				b2.draw(subj, m);
				cell(b2, 2, row, tag + "scale 2");
				probe(b2, tag + "scale2");

				var b3:BitmapData = new BitmapData(80, 80, true, 0);
				m = new Matrix();
				m.rotate(Math.PI / 4);
				m.translate(40, 5);
				b3.draw(subj, m);
				cell(b3, 3, row, tag + "rot45+40,5");
				probe(b3, tag + "rot45");
			}
			finish();
		}
	}
}
