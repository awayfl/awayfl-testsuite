package {
	import flash.display.Sprite;
	import flash.events.*;
	import flash.media.*;
	import flash.utils.*;

	[SWF(width="256", height="256", frameRate="30", backgroundColor="#202020")]
	public class SoundSpectrumTest extends Sprite {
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

		public function SoundSpectrumTest() {

			var b:ByteArray = new ByteArray();
			b.length = 4000;
			b.position = 100;
			SoundMixer.computeSpectrum(b);
			check("length is 2048", b.length == 2048);
			check("position reset to 0", b.position == 0);
			check("silence is zero", maxAbs(spec()) == 0 && maxAbs(spec(true)) == 0);
			check("null output error 2007", errId(function():void { SoundMixer.computeSpectrum(null); }) == 2007);
			check("negative stretch error 2027", errId(function():void { SoundMixer.computeSpectrum(b, false, -1); }) == 2027);

			var ch:SoundChannel;
			var flat:Sound = pcm(88200, dc(0.5), dc(-0.25));
			var playing:Function = function():Boolean { return ch.position > 150 && maxAbs(spec()) > 0; };
			var clipped:Function = function():Boolean { return ch.position > 150 && spec()[0] > 0.99; };
			var moving:Function = function():Boolean { var a:Array = spec(); return ch.position > 150 && a[0] != a[10]; };

			step(function():void { ch = flat.play(0, 10); }, 0);
			until(playing, function():void {
				var a:Array = spec();
				check("waveform left channel", near(a[0], 0.5) && near(a[255], 0.5));
				check("waveform right channel", near(a[256], -0.25) && near(a[511], -0.25));
				buf.position = 0;
				check("big-endian float layout", buf.readUnsignedInt() == 0x3F000000);
				buf.position = 1024;
				check("right channel at byte 1024", buf.readUnsignedInt() == 0xBE800000);

				// 0.5 * 512 = 256 -> ln(256) / 4
				var f0:Array = spec(true, 0);
				check("fft dc bin left", near(f0[0], Math.log(256) / 4, 0.02));
				check("fft dc bin right", near(f0[256], Math.log(128) / 4, 0.02));
				check("fft stretch 0 skips odd bins", maxAbs(f0, 1, 256) < 0.02);
				var f1:Array = spec(true, 1);
				var f2:Array = spec(true, 2);
				check("fft stretch 1 keeps odd bins", near(f1[1], 1.27, 0.02) && near(f1[3], 1.0, 0.02));
				check("fft stretch 2 equals 1", f1.join() == f2.join());
				var f3:Array = spec(true, 3);
				check("fft stretch 3 doubles bins", f3[0] == f1[0] && f3[1] == f1[0] && f3[2] == f1[1] && f3[3] == f1[1]);
				ch.soundTransform = new SoundTransform(0.5);
			});
			until(function():Boolean { return near(spec()[0], 0.25); }, function():void {
				var a:Array = spec();
				check("channel volume applied", near(a[0], 0.25) && near(a[256], -0.125));
				var t:SoundTransform = new SoundTransform();
				t.leftToLeft = 0; t.leftToRight = 1; t.rightToLeft = 1; t.rightToRight = 0;
				ch.soundTransform = t;
			});
			until(function():Boolean { return near(spec()[0], -0.25); }, function():void {
				var a:Array = spec();
				check("channel swap applied", near(a[0], -0.25) && near(a[256], 0.5));
				ch.soundTransform = new SoundTransform(1, 1);
			});
			until(function():Boolean { return near(spec()[0], 0); }, function():void {
				var a:Array = spec();
				check("pan applied", near(a[0], 0) && near(a[256], -0.25 * Math.SQRT2));
				ch.soundTransform = new SoundTransform();
				SoundMixer.soundTransform = new SoundTransform(0.5);
			});
			until(function():Boolean { return near(spec()[0], 0.25); }, function():void {
				var a:Array = spec();
				check("mixer volume applied", near(a[0], 0.25) && near(a[256], -0.125));
				SoundMixer.soundTransform = new SoundTransform();
				ch.stop();
				ch = pcm(88200, dc(1.5), dc(-2)).play(0, 10);
			});
			until(clipped, function():void {
				var a:Array = spec();
				check("waveform clipped to [-1, 1]", near(a[0], 1) && near(a[256], -1));
				ch.stop();
				ch = pcm(88200, function(i:int):Number { return (i % 1000) / 1000; }, dc(0.1)).play(0, 10);
			});
			until(moving, function():void {
				var w0:Array = spec(false, 0), w1:Array = spec(false, 1), w2:Array = spec(false, 2), w3:Array = spec(false, 3);
				check("waveform stretch 0 takes every other sample", w0[1] == w1[2] && w0[100] == w1[200]);
				check("waveform stretch 2 equals 1", w1.join() == w2.join());
				check("waveform stretch 3 doubles samples", w3[0] == w1[0] && w3[1] == w1[0] && w3[2] == w1[1]);
				ch.stop();
				ch = pcm(88200,
					function(i:int):Number { return 0.5 * Math.sin(2 * Math.PI * i / 32); },
					function(i:int):Number { return 0.5 * Math.sin(2 * Math.PI * i / 8); }).play(0, 10);
			});
			until(function():Boolean { return ch.position > 150 && maxAbs(spec(true, 0), 256 + 124, 256 + 133) > 0.9; }, function():void {
				var f:Array = spec(true, 0);
				check("fft tone left near bin 32", maxAbs(f, 28, 37) > 0.9 && maxAbs(f, 100, 256) < 0.6);
				check("fft tone right near bin 128", maxAbs(f, 256 + 124, 256 + 133) > 0.9 && maxAbs(f, 256 + 200, 512) < 0.6);
				SoundMixer.stopAll();
			});
			until(function():Boolean { return maxAbs(spec()) == 0; }, function():void { check("silence after stopAll", maxAbs(spec()) == 0); });
			next();
		}
	}
}
