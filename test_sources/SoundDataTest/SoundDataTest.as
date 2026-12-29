package {
	import flash.display.Sprite;
	import flash.events.*;
	import flash.media.*;
	import flash.utils.*;

	[SWF(width="256", height="256", frameRate="30", backgroundColor="#202020")]
	public class SoundDataTest extends Sprite {
		[Embed(source="tone.mp3", mimeType="application/octet-stream")]
		private var ToneBytes:Class;
		[Embed(source="tone.mp3")]
		private var ToneSound:Class;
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

		public function SoundDataTest() {

			var empty:Sound = new Sound();
			check("empty length 0", empty.length == 0);
			check("empty bytes 0", empty.bytesLoaded == 0 && empty.bytesTotal == 0);
			check("empty url null", empty.url == null);
			check("empty not buffering", !empty.isBuffering && !empty.isURLInaccessible);
			check("empty id3 object", empty.id3 is ID3Info && empty.id3.songName == null);
			check("empty extract 0", empty.extract(new ByteArray(), 10) == 0);

			var s:Sound = pcm(44100, square(0.5), square(0.25));
			check("pcm length", s.length == 1000);
			check("pcm bytes", s.bytesLoaded == 176400 && s.bytesTotal == 176400);
			var o:ByteArray = new ByteArray();
			check("extract count", s.extract(o, 100, 1000) == 100);
			check("extract writes 8 bytes per frame", o.position == 800 && o.length == 800);
			o.position = 0;
			var l:Number = o.readFloat(), r:Number = o.readFloat();
			check("extract interleaved stereo", near(Math.abs(l), 0.5) && near(Math.abs(r), 0.25));
			o.position = o.length;
			check("extract continues", s.extract(o, 10) == 10 && o.length == 880);
			check("extract clamps at end", s.extract(new ByteArray(), 100, 44050) == 50);
			check("extract past end 0", s.extract(new ByteArray(), 10) == 0);

			var m:ByteArray = new ByteArray();
			for (var i:int = 0; i < 44100; i++) m.writeShort(i % 128 < 64 ? 16384 : -16384);
			m.position = 0;
			var mono:Sound = new Sound();
			mono.loadPCMFromByteArray(m, 44100, "short", false, 44100);
			check("short mono consumed", m.position == 88200);
			check("short mono length and bytes", mono.length == 1000 && mono.bytesTotal == 88200);
			o = new ByteArray();
			mono.extract(o, 1, 1024);
			o.position = 0;
			l = o.readFloat(); r = o.readFloat();
			check("short mono extract", near(Math.abs(l), 0.5) && near(r, l));

			var bad:ByteArray = new ByteArray();
			bad.length = 80;
			check("bad format error 2005", errId(function():void { new Sound().loadPCMFromByteArray(bad, 10, "foo"); }) == 2005);
			check("short data error 2030", errId(function():void { new Sound().loadPCMFromByteArray(bad, 20); }) == 2030);

			var mp3:ByteArray = new ToneBytes();
			var c:Sound = new Sound();
			var events:Array = [];
			c.addEventListener(ProgressEvent.PROGRESS, function(e:Event):void { events.push(e.type); });
			c.addEventListener(Event.ID3, function(e:Event):void { events.push(e.type); });
			c.addEventListener(Event.COMPLETE, function(e:Event):void { events.push(e.type); });
			c.loadCompressedDataFromByteArray(mp3, mp3.length);
			check("compressed events", events.join() == "progress,id3");
			check("compressed consumed", mp3.position == mp3.length);
			check("compressed bytes", c.bytesLoaded == mp3.length && c.bytesTotal == mp3.length);
			check("compressed length", near(c.length, 1567, 80));
			var id3:ID3Info = c.id3;
			check("id3 fields", [id3.songName, id3.artist, id3.album, id3.genre, id3.track].join() == "Song,Art,Alb,Rock,3");
			check("id3 raw frame", id3.TIT2 == "Song");

			var emb:Sound = new ToneSound();
			check("embedded length", near(emb.length, 1567, 80));
			check("embedded bytes", emb.bytesLoaded > 20000 && emb.bytesLoaded == emb.bytesTotal);

			var level:Function = function(snd:Sound):Number {
				var x:ByteArray = new ByteArray();
				snd.extract(x, 2000, 10000);
				x.position = 0;
				var peak:Number = 0;
				while (x.bytesAvailable >= 4) peak = Math.max(peak, Math.abs(x.readFloat()));
				return peak;
			};
			until(function():Boolean { return level(c) > 0 && level(emb) > 0; }, function():void {
				check("compressed extract", near(level(c), 0.5, 0.08));
				check("embedded extract", near(level(emb), 0.5, 0.08));
			});
			next();
		}
	}
}
