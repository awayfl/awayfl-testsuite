package {
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.Loader;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.utils.ByteArray;

	[SWF(width="550", height="400", backgroundColor="#FFFFFF")]
	public class SimpleShapesDraw extends Sprite {
		[Embed(source="SimpleShapes.swf", mimeType="application/octet-stream")]
		private static var SwfData:Class;
		private var loader:Loader;

		public function SimpleShapesDraw() {
			stage.quality = "low";
			loader = new Loader();
			loader.contentLoaderInfo.addEventListener(Event.COMPLETE, onLoaded);
			loader.loadBytes(new SwfData() as ByteArray);
		}

		private function onLoaded(e:Event):void {
			stage.quality = "low";
			var bd:BitmapData = new BitmapData(550, 400, false, 0xFFFFFFFF);
			bd.draw(loader.content);
			addChild(new Bitmap(bd, "auto", false));
		}
	}
}
