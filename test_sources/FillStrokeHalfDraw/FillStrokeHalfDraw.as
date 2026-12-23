package {
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.Graphics;
	import flash.display.Sprite;

	[SWF(width="550", height="400", backgroundColor="#FFFFFF")]
	public class FillStrokeHalfDraw extends Sprite {
		public function FillStrokeHalfDraw() {
			stage.quality = "low";
			var s:Sprite = new Sprite();
			var graphics:Graphics = s.graphics;
			graphics.lineStyle(2, 0x000000);
			graphics.beginFill(0x00ccff);
			graphics.drawRect(40.5, 40.5, 160, 160);
			graphics.drawCircle(400, 120.5, 80);
			graphics.endFill();

			var bd:BitmapData = new BitmapData(550, 400, false, 0xFFFFFFFF);
			bd.draw(s);
			addChild(new Bitmap(bd, "auto", false));
		}
	}
}
