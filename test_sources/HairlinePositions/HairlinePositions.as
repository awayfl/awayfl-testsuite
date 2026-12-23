package {
	import flash.display.Sprite;

	[SWF(width="550", height="400", backgroundColor="#FFFFFF")]
	public class HairlinePositions extends Sprite {
		public function HairlinePositions() {
			stage.quality = "low";
			graphics.lineStyle(0, 0x000000);
			graphics.moveTo(40, 60);
			graphics.lineTo(500, 60);
			graphics.moveTo(40, 100.5);
			graphics.lineTo(500, 100.5);
			graphics.moveTo(40, 140.3);
			graphics.lineTo(500, 140.3);
			graphics.moveTo(40, 180.8);
			graphics.lineTo(500, 180.8);
			graphics.moveTo(80, 220);
			graphics.lineTo(80, 380);
			graphics.moveTo(120.5, 220);
			graphics.lineTo(120.5, 380);
			graphics.moveTo(160.3, 220);
			graphics.lineTo(160.3, 380);
		}
	}
}
