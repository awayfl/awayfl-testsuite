package {
	import flash.display.Loader;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.utils.ByteArray;

	[SWF(width="550", height="400", backgroundColor="#FFFFFF")]
	public class SimpleShapes extends Sprite {
		[Embed(source="SimpleShapes.swf", mimeType="application/octet-stream")]
		private static var SwfData:Class;
		private var loader:Loader;

		public function SimpleShapes() {
			stage.quality = "low";
			loader = new Loader();
			loader.contentLoaderInfo.addEventListener(Event.COMPLETE, onLoaded);
			loader.loadBytes(new SwfData() as ByteArray);
		}

		private function onLoaded(e:Event):void {
			stage.quality = "low";
			addChild(loader);
		}
	}
}
