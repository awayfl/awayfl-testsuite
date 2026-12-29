package {
	[SWF(width="128", height="96", frameRate="30", backgroundColor="#202020")]
	public class VideoH264FlvTest extends VideoTestBase {
		public function VideoH264FlvTest() {
			clip = "h264.flv";
			checkCodec = 7;
			rightColor = "green";
		}
	}
}
