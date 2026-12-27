package {
	import flash.display.BlendMode;
	import flash.display.Sprite;
	import flash.display.StageQuality;
	import flash.events.Event;

	[SWF(width="640", height="480", frameRate="24", backgroundColor="#FFFFFF")]
	public class BlendModesTest extends Sprite {
		private static const MODES:Array = [
			BlendMode.NORMAL, BlendMode.LAYER, BlendMode.MULTIPLY, BlendMode.SCREEN,
			BlendMode.LIGHTEN, BlendMode.DARKEN, BlendMode.DIFFERENCE, BlendMode.ADD,
			BlendMode.SUBTRACT, BlendMode.INVERT, BlendMode.ALPHA, BlendMode.ERASE,
			BlendMode.OVERLAY, BlendMode.HARDLIGHT
		];
		// backdrop stripes: mid red, mid green, mid blue, yellow, light gray, dark gray, cyan
		private static const STRIPES:Array = [0xC04040, 0x40A040, 0x4050C0, 0xE0D040, 0xD0D0D0, 0x303030, 0x40D0D0];

		public function BlendModesTest() {
			if (stage) init();
			else addEventListener(Event.ADDED_TO_STAGE, init);
		}

		private function init(e:Event = null):void {
			removeEventListener(Event.ADDED_TO_STAGE, init);
			stage.quality = StageQuality.LOW;
			for (var i:int = 0; i < MODES.length; i++) {
				addChild(makeCell(MODES[i], (i % 4) * 160, int(i / 4) * 120));
			}
		}

		private function makeCell(mode:String, cx:int, cy:int):Sprite {
			// cell container keeps each blend isolated from neighbouring cells
			var cell:Sprite = new Sprite();
			cell.x = cx;
			cell.y = cy;
			cell.blendMode = BlendMode.LAYER;

			var content:Sprite = new Sprite();
			cell.addChild(content);

			var bg:Sprite = new Sprite();
			for (var s:int = 0; s < STRIPES.length; s++) {
				bg.graphics.beginFill(STRIPES[s]);
				bg.graphics.drawRect(8 + s * 20, 8, 20, 104);
				bg.graphics.endFill();
			}
			content.addChild(bg);

			// foreground: opaque orange block, semi-transparent cyan block, light blue block
			var fg:Sprite = new Sprite();
			fg.graphics.beginFill(0xF08020);
			fg.graphics.drawRect(20, 20, 60, 36);
			fg.graphics.endFill();
			fg.graphics.beginFill(0x30C0E0, 0.5);
			fg.graphics.drawRect(50, 44, 60, 36);
			fg.graphics.endFill();
			fg.graphics.beginFill(0xC0C0FF, 0.75);
			fg.graphics.drawRect(90, 66, 44, 40);
			fg.graphics.endFill();
			fg.blendMode = mode;
			content.addChild(fg);

			// ALPHA and ERASE need a LAYER parent in Flash Player
			if (mode == BlendMode.ALPHA || mode == BlendMode.ERASE) {
				content.blendMode = BlendMode.LAYER;
			}
			return cell;
		}
	}
}
