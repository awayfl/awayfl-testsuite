package {
	import flash.display.MovieClip;
	public class ScriptClip extends MovieClip {
		public var ctorScripts:int = 0;
		public function ScriptClip() {
			super();
			addFrameScript(0, onCtorScript);
		}
		private function onCtorScript():void {
			ctorScripts++;
		}
	}
}
