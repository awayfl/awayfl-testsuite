package {
	import flash.display.Sprite;

	[SWF(width="550", height="400", backgroundColor="#FFFFFF")]
	public class StrokeHalf extends Sprite {
		public function StrokeHalf() {
			stage.quality = "low";
			graphics.lineStyle(2, 0x000000);
			graphics.drawRect(40.5, 40.5, 160, 160);
			graphics.drawCircle(400, 120.5, 80);
		}
	}
}
