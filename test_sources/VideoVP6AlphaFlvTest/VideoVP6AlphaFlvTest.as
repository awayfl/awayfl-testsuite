package {
	[SWF(width="128", height="96", frameRate="30", backgroundColor="#202020")]
	public class VideoVP6AlphaFlvTest extends VideoTestBase {
		public function VideoVP6AlphaFlvTest() {
			clip = "vp6a.flv";
			checkCodec = 5;
			rightColor = "none";
		}
	}
}
