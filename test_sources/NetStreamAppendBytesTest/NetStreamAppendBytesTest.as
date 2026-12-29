package {
	import flash.net.NetStreamAppendBytesAction;
	import flash.utils.ByteArray;

	[SWF(width="128", height="96", frameRate="30", backgroundColor="#202020")]
	public class NetStreamAppendBytesTest extends VideoTestBase {
		[Embed(source="spark.flv", mimeType="application/octet-stream")]
		private var Clip:Class;

		override protected function start():void {
			var all:ByteArray = new Clip() as ByteArray;
			ns.play(null);
			ns.appendBytesAction(NetStreamAppendBytesAction.RESET_BEGIN);
			var part:ByteArray = new ByteArray();
			part.writeBytes(all, 0, 500);
			ns.appendBytes(part);
			part = new ByteArray();
			part.writeBytes(all, 500);
			ns.appendBytes(part);
			ns.appendBytesAction(NetStreamAppendBytesAction.END_SEQUENCE);
			waitFor("buffer full", has("NetStream.Buffer.Full"), function():void {
				check("NetStream.Buffer.Full", true);
				waitFor("playback", function():Boolean { return video.videoWidth > 0 && ns.time > 0.2; }, function():void {
					check("onMetaData", meta != null && meta.width == 128);
					checkEqual("video size", video.videoWidth + "x" + video.videoHeight, "128x96");
					waitFor("later", function():Boolean { return ns.time >= 1; }, function():void {
						check("later frame", ns.time >= 0.95);
						done();
					});
				});
			});
		}
	}
}
