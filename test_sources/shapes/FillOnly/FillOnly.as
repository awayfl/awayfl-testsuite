package {
	import flash.display.Sprite;

	[SWF(width="550", height="400", backgroundColor="#FFFFFF")]
	public class FillOnly extends Sprite {
		public function FillOnly() {
			stage.quality = "low";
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
		}
	}
}
