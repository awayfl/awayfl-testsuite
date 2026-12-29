package {
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.display.StageAlign;
	import flash.display.StageScaleMode;
	import flash.events.NetStatusEvent;
	import flash.media.Video;
	import flash.net.NetConnection;
	import flash.net.NetStream;

	// Paused video frames on stage: scaled, rotated, translucent and masked.
	[SWF(width="384", height="192", frameRate="20", backgroundColor="#202020")]
	public class VideoRenderTest extends Sprite {
		private var streams:Array = [];

		public function VideoRenderTest() {
			stage.scaleMode = StageScaleMode.NO_SCALE;
			stage.align = StageAlign.TOP_LEFT;
			var u:String = loaderInfo.url;
			var base:String = u.substr(0, u.lastIndexOf("/") + 1) + "video/";
			var nc:NetConnection = new NetConnection();
			nc.connect(null);
			var a:NetStream = open(nc, base + "spark.flv");
			var b:NetStream = open(nc, base + "vp6a.flv");

			var v:Video = add(a, 0, 0, 128, 96);
			v = add(a, 128, 0, 256, 96);
			v = add(a, 96, 96, 96, 96);
			v.rotation = 90;
			v = add(a, 128, 96, 128, 96);
			v.alpha = 0.5;
			var holder:Sprite = new Sprite();
			holder.graphics.beginFill(0x808080);
			holder.graphics.drawRect(256, 96, 128, 96);
			addChild(holder);
			v = new Video(128, 96);
			v.attachNetStream(b);
			v.x = 256; v.y = 96;
			holder.addChild(v);
			var m:Shape = new Shape();
			m.graphics.beginFill(0);
			m.graphics.drawRect(256, 112, 128, 64);
			holder.addChild(m);
			v.mask = m;
		}

		private function add(ns:NetStream, x:Number, y:Number, w:int, h:int):Video {
			var v:Video = new Video(w, h);
			v.attachNetStream(ns);
			v.x = x; v.y = y;
			addChild(v);
			return v;
		}

		private function open(nc:NetConnection, url:String):NetStream {
			var ns:NetStream = new NetStream(nc);
			ns.client = { onMetaData: function(o:Object):void {} };
			ns.addEventListener(NetStatusEvent.NET_STATUS, function(e:NetStatusEvent):void {
				if (e.info.code == "NetStream.Buffer.Full") ns.pause();
			});
			ns.play(url);
			streams.push(ns);
			return ns;
		}
	}
}
