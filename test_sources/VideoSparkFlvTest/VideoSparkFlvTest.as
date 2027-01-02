package {
	[SWF(width="128", height="96", frameRate="30", backgroundColor="#202020")]
	public class VideoSparkFlvTest extends VideoTestBase {
		public function VideoSparkFlvTest() {
			clip = "spark.flv";
			checkCodec = 2;
			rightColor = "green";
		}
	}
}
