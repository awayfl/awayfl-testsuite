package {
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.events.NetStatusEvent;
	import flash.media.Video;
	import flash.net.NetConnection;
	import flash.net.NetStream;
	import flash.utils.Timer;
	import flash.events.TimerEvent;
	import flash.utils.getTimer;

	// Shared playback checks for the synthetic 128x96, 2 second clips.
	// Left half is red for the first second and blue after; right half is green.
	public class VideoTestBase extends GridTestBase {
		protected var nc:NetConnection;
		protected var ns:NetStream;
		protected var video:Video;
		protected var seen:Object = {};
		protected var meta:Object;
		protected var clip:String;
		protected var rightColor:String = "green";
		protected var checkCodec:int = -1;
		private var timer:Timer;
		private var cond:Function;
		private var then:Function;
		private var deadline:int;
		private var label:String;

		override protected function setup():void {
			maxFrames = 0;
			timer = new Timer(30);
			timer.addEventListener(TimerEvent.TIMER, onTick);
			timer.start();
			nc = new NetConnection();
			nc.connect(null);
			ns = new NetStream(nc);
			ns.client = { onMetaData: onMetaData, onPlayStatus: onPlayStatus };
			ns.addEventListener(NetStatusEvent.NET_STATUS, onStatus);
			video = new Video(128, 96);
			addChild(video);
			video.attachNetStream(ns);
			after(0, start);
		}

		protected function start():void {
			ns.play(url(clip));
			waitFor("play start", has("NetStream.Play.Start"), onStart);
		}

		protected function url(file:String):String {
			var u:String = loaderInfo.url;
			return u.substr(0, u.lastIndexOf("/") + 1) + "video/" + file;
		}

		protected function onMetaData(info:Object):void { meta = info; }
		protected function onPlayStatus(info:Object):void { seen[info.code] = true; }
		protected function onStatus(e:NetStatusEvent):void { seen[e.info.code] = true; }
		protected function has(code:String):Function { return function():Boolean { return seen[code] == true; }; }

		protected function waitFor(name:String, c:Function, next:Function, ms:int = 6000):void {
			label = name; cond = c; then = next; deadline = getTimer() + ms;
		}

		protected function after(ms:int, next:Function):void {
			var t:int = getTimer() + ms;
			waitFor("delay", function():Boolean { return getTimer() >= t; }, next, ms + 2000);
		}

		private function onTick(e:TimerEvent):void {
			if (cond == null) return;
			var ok:Boolean = cond();
			if (!ok && getTimer() < deadline) return;
			var next:Function = then;
			cond = null;
			if (!ok) { check("wait " + label, false); done(); return; }
			next();
		}

		protected function done():void {
			timer.stop();
			if (ns) ns.close();
			finish();
		}

		protected function colorAt(d:DisplayObject, x:int, y:int):String {
			var b:BitmapData = new BitmapData(x + 1, y + 1, true, 0);
			b.draw(d);
			var c:uint = b.getPixel32(x, y);
			b.dispose();
			if ((c >>> 24) < 40) return "none";
			var r:int = (c >> 16) & 255, g:int = (c >> 8) & 255, bl:int = c & 255;
			if (r > 180 && g < 80 && bl < 80) return "red";
			if (g > 180 && r < 80 && bl < 80) return "green";
			if (bl > 180 && r < 80 && g < 80) return "blue";
			return "other";
		}

		protected function colorIs(c:String):Function { return function():Boolean { return colorAt(video, 32, 48) == c; }; }

		private function onStart():void {
			check("NetStream.Play.Start", true);
			waitFor("frame", function():Boolean { return meta != null && ns.time > 0.2 && video.videoWidth > 0; }, onPlaying);
		}

		private function onPlaying():void {
			check("NetStream.Buffer.Full", seen["NetStream.Buffer.Full"] == true);
			check("onMetaData duration", Math.abs(meta.duration - 2) < 0.5);
			checkEqual("onMetaData size", meta.width + "x" + meta.height, "128x96");
			checkEqual("video size", video.videoWidth + "x" + video.videoHeight, "128x96");
			check("bytes loaded", ns.bytesTotal > 0 && ns.bytesLoaded == ns.bytesTotal);
			check("buffer length", ns.bufferLength > 0);
			if (checkCodec >= 0) checkEqual("video codec", ns.videoCodec, checkCodec);
			checkEqual("first frame left", colorAt(video, 32, 48), "red");
			checkEqual("first frame right", colorAt(video, 96, 48), rightColor);
			ns.pause();
			check("NetStream.Pause.Notify", seen["NetStream.Pause.Notify"] == true);
			var t:Number = ns.time;
			after(250, function():void {
				check("time frozen while paused", Math.abs(ns.time - t) < 0.05);
				ns.resume();
				check("NetStream.Unpause.Notify", seen["NetStream.Unpause.Notify"] == true);
				ns.seek(1.0);
				waitFor("seek", has("NetStream.Seek.Notify"), onSeek);
			});
		}

		private function onSeek():void {
			check("NetStream.Seek.Notify", true);
			waitFor("seek frame", colorIs("blue"), function():void {
				check("seek shows later frame", ns.time >= 0.95);
				waitFor("stop", has("NetStream.Play.Stop"), function():void {
					check("NetStream.Play.Stop", true);
					check("time at end", ns.time > 1.7);
					checkEqual("last frame kept", colorAt(video, 32, 48), "blue");
					video.clear();
					checkEqual("clear", colorAt(video, 32, 48), "none");
					done();
				});
			});
		}
	}
}
