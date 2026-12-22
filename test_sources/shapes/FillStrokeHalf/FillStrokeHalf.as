package {
	import flash.display.Sprite;

	[SWF(width="550", height="400", backgroundColor="#FFFFFF")]
	public class FillStrokeHalf extends Sprite {
		public function FillStrokeHalf() {
			stage.quality = "low";
			graphics.lineStyle(2, 0x000000);
			graphics.beginFill(0x00ccff);
			graphics.drawRect(40.5, 40.5, 160, 160);
			graphics.drawCircle(400, 120.5, 80);
			graphics.endFill();
		}
	}
}
