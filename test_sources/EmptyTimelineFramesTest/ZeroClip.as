package {
	import flash.display.MovieClip;
	public class ZeroClip extends MovieClip {
		public var ctorScripts:int = 0;
		public function ZeroClip() {
			super();
			addFrameScript(0, onCtorScript);
		}
		private function onCtorScript():void {
			ctorScripts++;
		}
	}
}
