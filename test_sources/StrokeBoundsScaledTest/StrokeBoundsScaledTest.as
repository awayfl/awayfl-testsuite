package {
	import flash.display.LineScaleMode;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.text.TextField;

	// getBounds/getRect/width of scaled shapes with each LineScaleMode
	public class StrokeBoundsScaledTest extends Sprite {
		private var tf:TextField;

		public function StrokeBoundsScaledTest() {
			tf = new TextField();
			tf.width = 800;
			tf.height = 600;
			addChild(tf);
			// 4px stroke on a 5 x 20 upscale, 1px stroke on a 0.5 downscale
			run("thick", 4, 5, 20);
			run("thin", 1, 0.5, 0.5);
		}

		private function run(name:String, thickness:Number, sx:Number, sy:Number):void {
			var modes:Array = [LineScaleMode.NORMAL, LineScaleMode.NONE, LineScaleMode.HORIZONTAL, LineScaleMode.VERTICAL];
			for each (var m:String in modes) {
				var s:Shape = new Shape();
				s.graphics.lineStyle(thickness, 0xff0000, 1, false, m);
				s.graphics.drawRect(0, 0, 10, 10);
				s.scaleX = sx;
				s.scaleY = sy;
				s.x = 400;
				addChild(s);
				var b:Object = s.getBounds(this);
				var r:Object = s.getRect(this);
				var line:String = "SB|" + name + " " + m + " b=" + b.x + "," + b.y + "," + b.width + "," + b.height
					+ " r=" + r.x + "," + r.y + "," + r.width + "," + r.height
					+ " w=" + s.width + " h=" + s.height;
				trace(line);
				tf.text += line + "\n";
				removeChild(s);
			}
		}
	}
}
