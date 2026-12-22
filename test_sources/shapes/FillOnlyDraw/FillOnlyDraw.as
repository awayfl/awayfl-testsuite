package {
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.Graphics;
	import flash.display.Sprite;

	[SWF(width="550", height="400", backgroundColor="#FFFFFF")]
	public class FillOnlyDraw extends Sprite {
		public function FillOnlyDraw() {
			stage.quality = "low";
			var s:Sprite = new Sprite();
			var graphics:Graphics = s.graphics;
			graphics.beginFill(0x00ccff);
			graphics.drawRect(40, 40, 160, 160);
			graphics.drawCircle(400, 120, 80);
			graphics.endFill();
			graphics.beginFill(0xff8800);
			graphics.moveTo(120, 230);
			graphics.lineTo(170, 360);
			graphics.lineTo(70, 360);
			graphics.lineTo(120, 230);
			graphics.endFill();

			var bd:BitmapData = new BitmapData(550, 400, false, 0xFFFFFFFF);
			bd.draw(s);
			addChild(new Bitmap(bd, "auto", false));
		}
	}
}
