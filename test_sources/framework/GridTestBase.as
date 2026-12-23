package {
	import flash.display.Graphics;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.display.StageAlign;
	import flash.display.StageScaleMode;
	import flash.events.Event;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;

	/**
	 * Minimal shared grid layout and execution base class for AwayFL AS3 tests.
	 * Subclasses override setup() (and optionally onTestFrame(frame)) to draw visual
	 * panels and emit headless trace checks.
	 */
	public class GridTestBase extends Sprite {
		protected var gridCols:int = 2;
		protected var gridRows:int = 2;
		protected var stageWidth:int = 550;
		protected var stageHeight:int = 400;
		protected var cellWidth:int = 275;
		protected var cellHeight:int = 200;
		protected var maxFrames:int = 3;
		protected var frameCount:int = 0;
		protected var checksPassed:int = 0;
		protected var checksFailed:int = 0;
		private var _finished:Boolean = false;

		public function GridTestBase() {
			if (stage) {
				onAddedToStage(null);
			} else {
				addEventListener(Event.ADDED_TO_STAGE, onAddedToStage);
			}
		}

		private function onAddedToStage(e:Event):void {
			if (e) removeEventListener(Event.ADDED_TO_STAGE, onAddedToStage);
			if (stage) {
				stage.scaleMode = StageScaleMode.NO_SCALE;
				stage.align = StageAlign.TOP_LEFT;
			}
			setup();
			addEventListener(Event.ENTER_FRAME, onEnterFrameInternal);
		}

		/** Override in subclasses to build panels and run initial checks. */
		protected function setup():void {
		}

		/** Override in subclasses for multi-frame updates and checks. */
		protected function onTestFrame(frame:int):void {
		}

		private function onEnterFrameInternal(e:Event):void {
			if (_finished) return;
			frameCount++;
			onTestFrame(frameCount);
			if (maxFrames > 0 && frameCount >= maxFrames) {
				finish();
			}
		}

		protected function initGrid(cols:int = 2, rows:int = 2, width:int = 550, height:int = 400, bgColor:uint = 0x102A4C):void {
			gridCols = cols;
			gridRows = rows;
			stageWidth = width;
			stageHeight = height;
			cellWidth = Math.floor(width / cols);
			cellHeight = Math.floor(height / rows);

			graphics.clear();
			graphics.beginFill(bgColor);
			graphics.drawRect(0, 0, width, height);
			graphics.endFill();
		}

		protected function addPanel(col:int, row:int, title:String, panelColor:uint = 0x1B4F8F):Sprite {
			var px:int = col * cellWidth;
			var py:int = row * cellHeight;
			var pad:int = 6;

			var bg:Shape = new Shape();
			bg.graphics.beginFill(panelColor);
			bg.graphics.drawRect(px + pad, py + pad, cellWidth - pad * 2, cellHeight - pad * 2);
			bg.graphics.endFill();
			addChild(bg);

			labelAt(this, px + pad + 8, py + pad + 4, title, 0xFFFFFF, 12);

			var content:Sprite = new Sprite();
			content.x = px + pad + 8;
			content.y = py + pad + 26;
			addChild(content);
			return content;
		}

		protected function makeGrid(w:int, h:int, c0:uint = 0xE04848, c1:uint = 0xF2C230, cell:int = 20):Sprite {
			var s:Sprite = new Sprite();
			var g:Graphics = s.graphics;
			var cols:int = Math.ceil(w / cell);
			var rows:int = Math.ceil(h / cell);
			for (var r:int = 0; r < rows; r++) {
				for (var c:int = 0; c < cols; c++) {
					g.beginFill(((r + c) & 1) ? c1 : c0);
					g.drawRect(c * cell, r * cell, cell, cell);
					g.endFill();
				}
			}
			// Red origin cell at (0,0)
			g.beginFill(0xFF2020);
			g.drawRect(0, 0, cell, cell);
			g.endFill();
			return s;
		}

		protected function mark(target:Sprite, x:int, y:int, color:uint = 0x28C850, cell:int = 20):void {
			target.graphics.beginFill(color);
			target.graphics.drawRect(x, y, cell, cell);
			target.graphics.endFill();
		}

		protected function outline(parent:Sprite, x:Number, y:Number, w:Number, h:Number, color:uint = 0xFFFFFF):Shape {
			var s:Shape = new Shape();
			s.graphics.lineStyle(1, color, 0.9);
			s.graphics.drawRect(0, 0, w, h);
			s.x = x;
			s.y = y;
			parent.addChild(s);
			return s;
		}

		protected function labelAt(parent:Sprite, x:Number, y:Number, text:String, color:uint = 0xFFFFFF, size:int = 12):TextField {
			var tf:TextField = new TextField();
			tf.autoSize = TextFieldAutoSize.LEFT;
			tf.defaultTextFormat = new TextFormat("_sans", size, color, true);
			tf.text = text;
			tf.x = x;
			tf.y = y;
			tf.selectable = false;
			parent.addChild(tf);
			return tf;
		}

		protected function check(name:String, condition:Boolean, detail:String = ""):void {
			if (condition) {
				checksPassed++;
				trace("[PASS] " + name);
			} else {
				checksFailed++;
				trace("[FAIL] " + name + (detail ? ": " + detail : ""));
			}
		}

		protected function checkEqual(name:String, actual:*, expected:*):void {
			check(name, actual == expected, "expected " + expected + ", got " + actual);
		}

		protected function finish():void {
			if (_finished) return;
			_finished = true;
			removeEventListener(Event.ENTER_FRAME, onEnterFrameInternal);
			trace("DONE passed=" + checksPassed + " failed=" + checksFailed);
		}
	}
}
