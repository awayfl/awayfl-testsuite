package {
	import flash.display.*;
	import flash.events.*;
	import flash.utils.getQualifiedClassName;

	[SWF(width="128", height="128", frameRate="30", backgroundColor="#ffffff")]
	public class EmptyTimelineFramesTest extends MovieClip {
		public var placedZero:MovieClip;
		public var placedUnlinked:MovieClip;
		public var placedOne:MovieClip;
		private var clips:Array = [];
		private var labels:Array = ["a timeline zero", "a2 timeline zero unlinked", "b new ZeroClip", "c new MovieClip", "c2 new ScriptClip", "d timeline one-frame"];
		private var fired:Array = [];
		private var ctor:ScriptClip;
		private var n:int = 0;
		private var started:Boolean = false;

		public function EmptyTimelineFramesTest() {
			ctor = new ScriptClip();
			addEventListener(Event.ENTER_FRAME, onFirst);
		}

		private function log(s:String):void {
			trace(s);
		}

		private function str(e:Error):String {
			return "error #" + e.errorID + " " + e.message;
		}

		private function onFirst(e:Event):void {
			removeEventListener(Event.ENTER_FRAME, onFirst);
			try {
				var b:ZeroClip = new ZeroClip();
				var c:MovieClip = new MovieClip();
				clips = [getChildByName("placedZero"), getChildByName("placedUnlinked"), b, c, ctor, getChildByName("placedOne")];
				for (var i:int = 0; i < clips.length; i++) {
					fired.push(0);
					var mc:MovieClip = clips[i] as MovieClip;
					if (!mc) { log(labels[i] + ": missing"); continue; }
					if (!mc.parent) addChild(mc);
					show(i, "init");
					try {
						mc.addFrameScript(0, makeScript(i));
					} catch (err:Error) {
						log(labels[i] + " addFrameScript: " + str(err));
					}
				}
				started = true;
				addEventListener(Event.ENTER_FRAME, onFrame);
			} catch (e2:Error) {
				log("setup: " + str(e2));
				trace("DONE");
			}
		}

		private function makeScript(i:int):Function {
			return function():void { fired[i]++; };
		}

		private function show(i:int, phase:String, full:Boolean = true):void {
			var mc:MovieClip = clips[i] as MovieClip;
			if (!mc) return;
			var s:String = labels[i] + " [" + phase + "] ";
			try {
				if (full) {
					s += "tf=" + mc.totalFrames + " fl=" + mc.framesLoaded + " cf=" + mc.currentFrame;
					if (phase != "init") s += " script=" + fired[i];
					if (phase == "init") s += " class=" + getQualifiedClassName(mc);
					if (phase != "init" && (mc is ZeroClip || mc is ScriptClip))
						s += " ctorScript=" + (mc is ZeroClip ? ZeroClip(mc).ctorScripts : ScriptClip(mc).ctorScripts);
				} else {
					s += "cf=" + mc.currentFrame;
				}
			} catch (err:Error) {
				s += str(err);
			}
			log(s);
		}

		private function onFrame(e:Event):void {
			n++;
			if (n == 4) {
				for (var i:int = 0; i < clips.length; i++) {
					var mc:MovieClip = clips[i] as MovieClip;
					if (!mc) continue;
					show(i, "after 4 frames");
					var s:String = labels[i] + " [gotoAndStop(1)] ";
					try { mc.gotoAndStop(1); s += "cf=" + mc.currentFrame; } catch (e1:Error) { s += str(e1); }
					s += " | [play] ";
					try { mc.play(); s += "cf=" + mc.currentFrame; } catch (e2:Error) { s += str(e2); }
					log(s);
				}
			}
			if (n == 7) {
				removeEventListener(Event.ENTER_FRAME, onFrame);
				for (var j:int = 0; j < clips.length; j++)
					if (clips[j]) show(j, "final");
				log("DONE");
			}
		}
	}
}
