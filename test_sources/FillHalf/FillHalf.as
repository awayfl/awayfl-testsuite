package {
	import flash.display.Sprite;

	[SWF(width="550", height="400", backgroundColor="#FFFFFF")]
	public class FillHalf extends Sprite {
		public function FillHalf() {
			stage.quality = "low";
			graphics.beginFill(0x00ccff);
			graphics.drawRect(40.5, 40.5, 160, 160);
			graphics.drawCircle(400, 120.5, 80);
			graphics.endFill();
		}
	}
}
