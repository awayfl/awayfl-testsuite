package {
	import flash.display.Sprite;
	import flash.events.*;
	import flash.media.*;
	import flash.utils.*;

	[SWF(width="256", height="256", frameRate="30", backgroundColor="#202020")]
	public class SoundChannelTest extends Sprite {
		private var steps:Array = [];
		private var buf:ByteArray = new ByteArray();

		private function check(label:String, ok:Boolean):void {
			trace((ok ? "PASS " : "FAIL ") + label);
		}

		private function near(a:Number, b:Number, tol:Number = 0.01):Boolean {
			return Math.abs(a - b) <= tol;
		}

		private function errId(f:Function):int {
			try { f(); } catch (e:Error) { return e.errorID; }
			return 0;
		}

		private function pcm(frames:int, l:Function, r:Function):Sound {
			var b:ByteArray = new ByteArray();
			for (var i:int = 0; i < frames; i++) {
				b.writeFloat(l(i));
				b.writeFloat(r(i));
			}
			b.position = 0;
			var s:Sound = new Sound();
			s.loadPCMFromByteArray(b, frames);
			return s;
		}

		private function dc(v:Number):Function {
			return function(i:int):Number { return v; };
		}

		private function square(v:Number):Function {
			return function(i:int):Number { return (i % 128) < 64 ? v : -v; };
		}

		private function spec(fft:Boolean = false, stretch:int = 0):Array {
			SoundMixer.computeSpectrum(buf, fft, stretch);
			var a:Array = [];
			for (var i:int = 0; i < 512; i++) a.push(buf.readFloat());
			return a;
		}

		private function maxAbs(a:Array, from:int = 0, to:int = 512):Number {
			var m:Number = 0;
			for (var i:int = from; i < to; i++) m = Math.max(m, Math.abs(a[i]));
			return m;
		}

		private function step(f:Function, delay:int = 350):void {
			steps.push([f, delay]);
		}

		// wait until cond is true, then continue
		private function until(cond:Function, f:Function):void {
			steps.push([f, -1, cond, 0]);
		}

		private function next():void {
			if (steps.length == 0) {
				SoundMixer.stopAll();
				trace("DONE");
				return;
			}
			var s:Array = steps[0];
			if (s[1] < 0) {
				setTimeout(function():void {
					if (s[2]() || ++s[3] > 60) {
						steps.shift();
						s[0]();
						next();
					} else {
						next();
					}
				}, 50);
				return;
			}
			steps.shift();
			setTimeout(function():void { s[0](); next(); }, s[1]);
		}

		public function SoundChannelTest() {

			var t:SoundTransform = new SoundTransform();
			check("transform defaults", [t.volume, t.pan, t.leftToLeft, t.leftToRight, t.rightToLeft, t.rightToRight].join() == "1,0,1,0,0,1");
			t = new SoundTransform(0.5, 0.5);
			check("transform ctor", t.volume == 0.5 && near(t.pan, 0.5, 0.0001));
			check("pan sets matrix", near(t.leftToLeft, Math.sqrt(0.5), 0.0001) && near(t.rightToRight, Math.sqrt(1.5), 0.0001));
			t.leftToRight = 0.25;
			t.rightToLeft = 0.75;
			check("cross matrix", t.leftToRight == 0.25 && t.rightToLeft == 0.75 && t.pan == 0);
			t.pan = -1;
			check("pan resets cross matrix", t.leftToRight == 0 && t.rightToLeft == 0 && t.rightToRight == 0);

			check("mixer bufferTime default", SoundMixer.bufferTime == 5);
			SoundMixer.bufferTime = 10;
			check("mixer bufferTime set", SoundMixer.bufferTime == 10);
			SoundMixer.bufferTime = 5;
			check("sounds accessible", SoundMixer.areSoundsInaccessible() == false);
			var g:SoundTransform = new SoundTransform(0.5);
			SoundMixer.soundTransform = g;
			g.volume = 0.2;
			check("mixer transform copied", SoundMixer.soundTransform.volume == 0.5);
			SoundMixer.soundTransform = new SoundTransform();

			var ev:SampleDataEvent = new SampleDataEvent(SampleDataEvent.SAMPLE_DATA, false, false, 7, buf);
			check("SampleDataEvent fields", ev.position == 7 && ev.data == buf && SampleDataEvent(ev.clone()).position == 7);

			var tone:Sound = pcm(88200, square(0.5), square(0.25));
			var ch:SoundChannel = tone.play(0, 10, new SoundTransform(0.5));
			check("channel transform from play", ch.soundTransform.volume == 0.5);
			var copy:SoundTransform = ch.soundTransform;
			copy.volume = 0.1;
			check("channel transform copied", ch.soundTransform.volume == 0.5);
			ch.soundTransform = new SoundTransform();

			var p:Number;
			until(function():Boolean { return ch.position > 150 && ch.leftPeak > 0.4; }, function():void {
				check("position advances in ms", ch.position > 150 && ch.position < 2000);
				check("leftPeak", near(ch.leftPeak, 0.5, 0.02));
				check("rightPeak", near(ch.rightPeak, 0.25, 0.02));
				ch.soundTransform = new SoundTransform(0.5, -1);
			});
			until(function():Boolean { return ch.rightPeak == 0; }, function():void {
				check("peaks follow transform", near(ch.leftPeak, 0.25 * Math.SQRT2, 0.02) && near(ch.rightPeak, 0));
				ch.stop();
				p = ch.position;
			});
			step(function():void {
				check("stop freezes position", p > 150 && ch.position == p);
				check("stop clears peaks", ch.leftPeak == 0 && ch.rightPeak == 0);
			}, 200);

			var shortSnd:Sound = pcm(8820, square(0.3), square(0.3));
			var done:int = 0, t0:int, took:int, c2:SoundChannel;
			step(function():void {
				t0 = getTimer();
				c2 = shortSnd.play(0, 2);
				c2.addEventListener(Event.SOUND_COMPLETE, function(e:Event):void { done++; took = getTimer() - t0; });
			}, 0);
			until(function():Boolean { return done > 0; }, function():void {
				check("soundComplete fired once", done == 1);
				check("two loops take about 400ms", took > 300 && took < 1500);
				check("position at end", near(c2.position, 200, 1));
			});

			var a:SoundChannel, b:SoundChannel, stoppedDone:int = 0;
			step(function():void {
				a = shortSnd.play();
				b = shortSnd.play();
				a.addEventListener(Event.SOUND_COMPLETE, function(e:Event):void { stoppedDone++; });
				b.addEventListener(Event.SOUND_COMPLETE, function(e:Event):void { stoppedDone++; });
				SoundMixer.stopAll();
			}, 0);
			step(function():void { check("stopAll stops every channel", stoppedDone == 0); }, 600);

			var gen:Sound = new Sound();
			var positions:Array = [];
			var genDone:Boolean = false, gc:SoundChannel;
			gen.addEventListener(SampleDataEvent.SAMPLE_DATA, function(e:SampleDataEvent):void {
				positions.push(e.position);
				if (positions.length <= 3) {
					for (var i:int = 0; i < 4096; i++) {
						e.data.writeFloat(0.25);
						e.data.writeFloat(0.25);
					}
				}
			});
			step(function():void {
				gc = gen.play();
				check("sampleData requested on play", positions.length > 0 && positions[0] == 0);
				gc.addEventListener(Event.SOUND_COMPLETE, function(e:Event):void { genDone = true; });
			}, 0);
			until(function():Boolean { return genDone; }, function():void {
				check("sampleData positions", positions.join() == "0,4096,8192,12288");
				check("sampleData stream completes", genDone && near(gc.position, 12288 / 44.1, 1));
			});
			next();
		}
	}
}
