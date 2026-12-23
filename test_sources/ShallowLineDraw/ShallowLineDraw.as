package {
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.Graphics;
	import flash.display.Sprite;

	[SWF(width="550", height="400", backgroundColor="#FFFFFF")]
	public class ShallowLineDraw extends Sprite {
		public function ShallowLineDraw() {
			stage.quality = "low";
			var s:Sprite = new Sprite();
			var graphics:Graphics = s.graphics;
			graphics.lineStyle(2, 0x000000);
			graphics.moveTo(40, 80);
			graphics.lineTo(480, 240.1469);
			graphics.moveTo(40, 260.5);
			graphics.lineTo(480, 338.0839);
			graphics.moveTo(40, 340);
			graphics.lineTo(500, 340);
			graphics.lineStyle(0, 0x000000);
			graphics.moveTo(40, 370);
			graphics.lineTo(500, 370);

			var bd:BitmapData = new BitmapData(550, 400, false, 0xFFFFFFFF);
			bd.draw(s);
			addChild(new Bitmap(bd, "auto", false));
		}
	}
}
