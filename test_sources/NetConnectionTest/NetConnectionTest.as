package {
	import flash.events.NetStatusEvent;
	import flash.media.SoundTransform;
	import flash.media.Video;
	import flash.net.NetConnection;
	import flash.net.NetStream;
	import flash.utils.setTimeout;

	[SWF(width="128", height="96", frameRate="30", backgroundColor="#202020")]
	public class NetConnectionTest extends GridTestBase {
		private var log:Array = [];
		private var nc:NetConnection;
		private var ns:NetStream;

		private function err(f:Function):int {
			try { f(); } catch (e:Error) { return e.errorID; }
			return 0;
		}

		override protected function setup():void {
			maxFrames = 0;
			nc = new NetConnection();
			nc.addEventListener(NetStatusEvent.NET_STATUS, function(e:NetStatusEvent):void { log.push(e.info.code + "/" + e.info.level); });
			checkEqual("initially disconnected", nc.connected, false);
			checkEqual("initial uri", nc.uri, null);
			checkEqual("client defaults to self", nc.client, nc);
			checkEqual("objectEncoding", nc.objectEncoding, 3);
			checkEqual("protocol before connect", err(function():void { nc.protocol; }), 2126);
			checkEqual("stream before connect", err(function():void { new NetStream(nc); }), 2126);
			nc.connect(null);
			checkEqual("connected", nc.connected, true);
			checkEqual("uri", nc.uri, "null");
			checkEqual("protocol", nc.protocol, "rtmp");
			checkEqual("events", log.join(","), "NetConnection.Connect.Success/status");
			nc.connect(null);
			checkEqual("reconnect", log.join(","), "NetConnection.Connect.Success/status,NetConnection.Connect.Closed/status,NetConnection.Connect.Success/status");

			ns = new NetStream(nc);
			checkEqual("stream client", ns.client, ns);
			checkEqual("null client", err(function():void { ns.client = null; }), 2004);
			checkEqual("time", ns.time, 0);
			checkEqual("bufferTime", ns.bufferTime, 0);
			ns.bufferTime = 2;
			checkEqual("bufferTime set", ns.bufferTime, 2);
			checkEqual("bufferLength", ns.bufferLength, 0);
			checkEqual("bytesLoaded", ns.bytesLoaded, 0);
			checkEqual("bytesTotal", ns.bytesTotal, 0);
			checkEqual("default volume", ns.soundTransform.volume, 1);
			ns.soundTransform = new SoundTransform(0.5, 0.25);
			checkEqual("volume", ns.soundTransform.volume, 0.5);
			check("pan", Math.abs(ns.soundTransform.pan - 0.25) < 0.05);
			checkEqual("checkPolicyFile", ns.checkPolicyFile, false);
			check("info", ns.info != null);

			var v:Video = new Video();
			checkEqual("default size", v.width + "x" + v.height, "320x240");
			v = new Video(0, 50);
			checkEqual("zero size", v.width + "x" + v.height, "320x240");
			v = new Video(100, 50);
			checkEqual("custom size", v.width + "x" + v.height, "100x50");
			v.width = 200;
			checkEqual("width scales", v.scaleX, 2);
			checkEqual("no frame size", v.videoWidth + "x" + v.videoHeight, "0x0");
			v.smoothing = true;
			v.deblocking = 3;
			checkEqual("smoothing", v.smoothing, true);
			checkEqual("deblocking", v.deblocking, 3);
			v.attachNetStream(ns);
			v.attachNetStream(null);

			var u:String = loaderInfo.url;
			ns.addEventListener(NetStatusEvent.NET_STATUS, function(e:NetStatusEvent):void {
				checkEqual("missing stream", e.info.code + "/" + e.info.level, "NetStream.Play.StreamNotFound/error");
				setTimeout(function():void {
					log = [];
					nc.close();
					checkEqual("closed", nc.connected, false);
					checkEqual("close event", log.join(","), "NetConnection.Connect.Closed/status");
					finish();
				}, 50);
			});
			ns.play(u.substr(0, u.lastIndexOf("/") + 1) + "video/missing.flv");
		}
	}
}
