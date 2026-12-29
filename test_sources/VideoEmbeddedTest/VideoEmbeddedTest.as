package {
	import flash.display.BitmapData;
	import flash.display.MovieClip;
	import flash.media.Video;

	// EmbeddedClip is a timeline sprite with Sorenson Spark and VP6 streams, added by embed.py.
	[SWF(width="256", height="96", frameRate="30", backgroundColor="#202020")]
	public class VideoEmbeddedTest extends GridTestBase {
		private var mc:MovieClip;

		private function colorAt(x:int):String {
			var b:BitmapData = new BitmapData(256, 96, true, 0);
			b.draw(mc);
			var c:uint = b.getPixel(x, 48);
			var r:int = (c >> 16) & 255, g:int = (c >> 8) & 255, bl:int = c & 255;
			if (r > 180 && g < 80 && bl < 80) return "red";
			if (g > 180 && r < 80 && bl < 80) return "green";
			if (bl > 180 && r < 80 && g < 80) return "blue";
			return "other";
		}

		private function sample(label:String, frame:int, left:String):void {
			mc.gotoAndStop(frame);
			checkEqual(label + " spark", colorAt(32) + "/" + colorAt(96), left + "/green");
			checkEqual(label + " vp6", colorAt(160) + "/" + colorAt(224), left + "/green");
		}

		override protected function setup():void {
			mc = new EmbeddedClip();
			addChild(mc);
			mc.stop();
			checkEqual("frames", mc.totalFrames, 20);
			var v:Video = mc.getChildByName("v0") as Video;
			check("child is Video", v != null);
			if (v) checkEqual("child size", v.width + "x" + v.height, "128x96");
			sample("start", 1, "red");
			sample("forward", 6, "red");
			sample("jump", 16, "blue");
			sample("back", 4, "red");
			sample("end", 20, "blue");
		}
	}
}
