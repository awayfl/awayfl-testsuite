package {
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.Graphics;
	import flash.display.Sprite;

	[SWF(width="550", height="400", backgroundColor="#FFFFFF")]
	public class StrokeHalfDraw extends Sprite {
		public function StrokeHalfDraw() {
			stage.quality = "low";
			var s:Sprite = new Sprite();
			var graphics:Graphics = s.graphics;
			graphics.lineStyle(2, 0x000000);
			graphics.drawRect(40.5, 40.5, 160, 160);
			graphics.drawCircle(400, 120.5, 80);

			var bd:BitmapData = new BitmapData(550, 400, false, 0xFFFFFFFF);
			bd.draw(s);
			addChild(new Bitmap(bd, "auto", false));
		}
	}
}
