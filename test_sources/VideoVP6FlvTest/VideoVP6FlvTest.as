package {
	[SWF(width="128", height="96", frameRate="30", backgroundColor="#202020")]
	public class VideoVP6FlvTest extends VideoTestBase {
		public function VideoVP6FlvTest() {
			clip = "vp6.flv";
			checkCodec = 4;
			rightColor = "green";
		}
	}
}
