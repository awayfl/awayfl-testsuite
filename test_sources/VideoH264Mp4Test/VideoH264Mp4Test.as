package {
	[SWF(width="128", height="96", frameRate="30", backgroundColor="#202020")]
	public class VideoH264Mp4Test extends VideoTestBase {
		public function VideoH264Mp4Test() {
			clip = "h264.mp4";
			checkCodec = 7;
			rightColor = "green";
		}
	}
}
