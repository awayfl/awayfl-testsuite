package
{
   import flash.display.BitmapData;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.events.UncaughtErrorEvent;
   import flash.filters.GlowFilter;
   import flash.geom.Matrix;
   import flash.text.TextField;
   import flash.text.TextFormat;

   /**
    * A cached container B holds a filtered child C, which holds a
    * cached child D. The outer cache is toggled off and on over
    * several frames, then C and B are removed and re-added. Each
    * step must keep drawing without an uncaught error; a stale
    * shared local node after the outer cache is taken over again
    * fails on the next toggle off.
    *
    * Public fields: frame, phase, boxes (each with passed / compared).
    */
   public class NestedCacheToggleTest extends Sprite
   {
      public var frame:int = 0;
      public var phase:String = "init";
      public var boxes:Array;

      private var _header:TextField;
      private var _host:Sprite;
      private var _b:Sprite;
      private var _c:Sprite;
      private var _d:Sprite;
      private var _viewport:Sprite;
      private var _preview:BitmapData;
      private var _current:int = -1;
      private var _wait:int = 0;
      private var _nudge:int = 0;
      private var _repeats:int = 0;
      private var _halted:Boolean = false;
      private var _lastError:String = "";

      private static const SETTLE:int = 5;
      private static const VIEW_W:int = 240;
      private static const VIEW_H:int = 200;
      private static const BX:Number = 40;
      private static const BY:Number = 40;

      public function NestedCacheToggleTest()
      {
         _header = makeText("nestedCacheToggleTest  init", 14, 0xffffff, 12, 6, 980, 28);
         addChild(_header);

         var frameShape:Sprite = new Sprite();
         frameShape.graphics.lineStyle(1, 0x9ec8f0);
         frameShape.graphics.beginFill(0x0d2a52);
         frameShape.graphics.drawRect(12, 40, VIEW_W + 2, VIEW_H + 2);
         frameShape.graphics.endFill();
         addChild(frameShape);

         _viewport = new Sprite();
         _viewport.x = 13;
         _viewport.y = 41;
         addChild(_viewport);

         _host = new Sprite();
         _host.name = "host";
         _viewport.addChild(_host);

         _b = paintBox("nestB", 0x3366CC, 160, 120);
         _b.cacheAsBitmap = true;
         _b.x = BX;
         _b.y = BY;
         _host.addChild(_b);

         _c = paintBox("nestC", 0xFFCC00, 70, 50);
         _c.filters = [new GlowFilter(0xFFFFFF, 1, 8, 8, 2, 1)];
         _c.x = 20;
         _c.y = 20;
         _b.addChild(_c);

         _d = paintBox("nestD", 0x22AA66, 30, 20);
         _d.cacheAsBitmap = true;
         _d.x = 30;
         _d.y = 20;
         _c.addChild(_d);

         boxes = [
            makeCase("c0", "1  build nest, first draw"),
            makeCase("c1", "2  outer cache off"),
            makeCase("c2", "3  outer cache on"),
            makeCase("c3", "4  outer cache off again"),
            makeCase("c4", "5  more on/off cycles"),
            makeCase("c5", "6  remove and re-add child"),
            makeCase("c6", "7  remove and re-add owner")
         ];

         var i:int;
         for (i = 0; i < boxes.length; i++)
         {
            var box:StatusBox = boxes[i] as StatusBox;
            box.x = 280 + (i % 2) * 360;
            box.y = 40 + int(i / 2) * 90;
            addChild(box);
         }

         if (loaderInfo)
            loaderInfo.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, onUncaught);

         addEventListener(Event.ENTER_FRAME, onEnterFrame);
         updateHeader();
      }

      private function makeCase(id:String, title:String):StatusBox
      {
         return new StatusBox(id, title);
      }

      private function onUncaught(e:UncaughtErrorEvent):void
      {
         _lastError = String(e.error);
         failCurrent("uncaught " + _lastError);
         _halted = true;
      }

      private function onEnterFrame(e:Event):void
      {
         frame++;
         if (_halted)
         {
            updateHeader();
            return;
         }

         if (_wait > 0)
         {
            _wait--;
            nudge();
            if (_wait == 0)
               finishStep();
            updateHeader();
            return;
         }

         if (frame < 8)
         {
            updateHeader();
            return;
         }

         beginStep(_current + 1);
         updateHeader();
      }

      private function beginStep(index:int):void
      {
         if (index >= boxes.length)
         {
            phase = "done";
            return;
         }

         _current = index;
         var box:StatusBox = boxes[_current] as StatusBox;
         box.setRunning();
         phase = box.caseId;
         _repeats = 0;

         try
         {
            if (index == 0)
            {
               // First draw of the built nest.
            }
            else if (index == 1)
               _b.cacheAsBitmap = false;
            else if (index == 2)
               _b.cacheAsBitmap = true;
            else if (index == 3)
               _b.cacheAsBitmap = false;
            else if (index == 4)
               _b.cacheAsBitmap = true;
            else if (index == 5)
               removeChildOf(_b, _c);
            else if (index == 6)
               removeChildOf(_host, _b);
         }
         catch (err:Error)
         {
            failCurrent("action " + err.message);
            return;
         }

         _wait = SETTLE;
      }

      private function finishStep():void
      {
         var box:StatusBox = boxes[_current] as StatusBox;
         if (box.compared)
            return;

         try
         {
            if (_current == 4)
            {
               // Four more on/off cycles, with a settle draw after each toggle.
               if (_repeats < 8)
               {
                  _b.cacheAsBitmap = !_b.cacheAsBitmap;
                  probeDraw();
                  _repeats++;
                  _wait = SETTLE;
                  return;
               }
            }
            else if (_current == 5)
            {
               if (_repeats < 8)
               {
                  if ((_repeats % 2) == 0)
                     addChildOf(_b, _c, 0);
                  else
                     removeChildOf(_b, _c);
                  probeDraw();
                  _repeats++;
                  _wait = SETTLE;
                  return;
               }
               if (_c.parent != _b)
                  addChildOf(_b, _c, 0);
            }
            else if (_current == 6)
            {
               if (_repeats < 8)
               {
                  if ((_repeats % 2) == 0)
                     addChildOf(_host, _b, 0);
                  else
                     removeChildOf(_host, _b);
                  probeDraw();
                  _repeats++;
                  _wait = SETTLE;
                  return;
               }
               if (_b.parent != _host)
                  addChildOf(_host, _b, 0);
            }

            _b.x = BX;
            _c.x = 20;
            _d.y = 20;
            probeDraw();
            if (isEmptyCapture())
            {
               failCurrent("empty capture");
               return;
            }
            box.setPassed("ok");
            // Start the next case in this frame so a crash on the
            // following render is shown on that case, not left as wait.
            if (_current + 1 < boxes.length)
               beginStep(_current + 1);
            else
               phase = "done";
         }
         catch (err:Error)
         {
            failCurrent("draw " + err.message);
         }
      }

      private function failCurrent(reason:String):void
      {
         _lastError = reason;
         if (_current >= 0 && _current < boxes.length)
         {
            var box:StatusBox = boxes[_current] as StatusBox;
            if (!box.compared)
               box.setFailed(reason);
         }
         // Leave later cases uncompared (red wait) if the player stops.
      }

      private function nudge():void
      {
         if (!_b || !_b.parent)
            return;
         _nudge = (_nudge + 1) % 3;
         _b.x = BX + _nudge;
      }

      private function probeDraw():void
      {
         if (_preview)
            _preview.dispose();
         _preview = new BitmapData(VIEW_W, VIEW_H, true, 0);
         var m:Matrix = new Matrix();
         m.translate(-_viewport.x + 13, -_viewport.y + 41);
         _preview.draw(_viewport, m);

         // Also draw the nest objects that are on a parent, so a
         // stale local node is hit on more than the stage walk.
         var pad:Matrix = new Matrix();
         pad.translate(8, 8);
         var scratch:BitmapData = new BitmapData(200, 160, true, 0);
         if (_b.parent)
            scratch.draw(_b, pad);
         if (_c.parent)
            scratch.draw(_c, pad);
         scratch.dispose();
      }

      private function isEmptyCapture():Boolean
      {
         if (!_preview)
            return true;
         var x:int;
         var y:int;
         var n:int = 0;
         for (y = 0; y < _preview.height; y += 2)
         {
            for (x = 0; x < _preview.width; x += 2)
            {
               if ((_preview.getPixel32(x, y) >> 24) & 0xff)
                  n++;
            }
         }
         return n < 8;
      }

      private function removeChildOf(parent:Sprite, child:Sprite):void
      {
         if (child.parent == parent)
            parent.removeChild(child);
      }

      private function addChildOf(parent:Sprite, child:Sprite, index:int):void
      {
         if (child.parent)
            child.parent.removeChild(child);
         if (index >= parent.numChildren)
            parent.addChild(child);
         else
            parent.addChildAt(child, index);
      }

      private function paintBox(name:String, color:uint, w:int, h:int):Sprite
      {
         var s:Sprite = new Sprite();
         s.name = name;
         s.graphics.beginFill(color);
         s.graphics.drawRect(0, 0, w, h);
         s.graphics.endFill();
         s.graphics.beginFill(0xffffff);
         s.graphics.drawCircle(w / 3, h / 3, Math.min(w, h) / 6);
         s.graphics.endFill();
         return s;
      }

      private function makeText(text:String, size:int, color:uint, x:Number, y:Number, w:Number, h:Number):TextField
      {
         var tf:TextField = new TextField();
         tf.defaultTextFormat = new TextFormat("_sans", size, color, true);
         tf.text = text;
         tf.x = x;
         tf.y = y;
         tf.width = w;
         tf.height = h;
         tf.selectable = false;
         tf.mouseEnabled = false;
         return tf;
      }

      private function updateHeader():void
      {
         var line:String = "nestedCacheToggleTest  " + phase + "  f" + frame;
         if (phase == "done" || _halted)
         {
            var i:int;
            var nPass:int = 0;
            var nDone:int = 0;
            for (i = 0; i < boxes.length; i++)
            {
               var box:StatusBox = boxes[i] as StatusBox;
               if (box.compared)
                  nDone++;
               if (box.passed)
                  nPass++;
            }
            line += "  " + nPass + "/" + boxes.length;
            if (_lastError)
               line += "  " + _lastError.substr(0, 80);
         }
         _header.text = line;
      }
   }
}
