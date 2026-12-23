package
{
   import flash.display.BitmapData;
   import flash.display.DisplayObject;
   import flash.display.DisplayObjectContainer;
   import flash.display.Shape;
   import flash.display.Sprite;
   import flash.filters.GlowFilter;
   import flash.geom.Point;
   import flash.geom.Rectangle;
   import flash.text.TextField;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFormat;

   /**
    * One labelled panel with a clipped viewport and a visual pass/fail
    * after a forced recache is compared to the live image.
    */
   public class CaseBox extends Sprite
   {
      public var caseId:String;
      public var expectOuterRecache:Boolean;
      public var passed:Boolean = false;
      public var compared:Boolean = false;
      public var diffPixels:int = -1;
      public var clipLeaks:int = -1;
      public var clipPassed:Boolean = false;
      public var emptyCapture:Boolean = false;

      public var viewport:Sprite;
      public var outer:Sprite;
      public var owner:Sprite;
      public var leaf:Sprite;
      public var masker:Sprite;
      public var outline:Shape;

      private var _status:TextField;
      private var _title:TextField;
      private var _shotA:BitmapData;
      private var _viewW:int;
      private var _viewH:int;

      public function CaseBox(id:String, title:String, viewW:int, viewH:int, expectOuterRecache:Boolean)
      {
         this.caseId = id;
         this.expectOuterRecache = expectOuterRecache;
         _viewW = viewW;
         _viewH = viewH;

         var bg:Shape = new Shape();
         bg.graphics.beginFill(0x1a4a86);
         bg.graphics.drawRoundRect(0, 0, 246, 292, 10, 10);
         bg.graphics.endFill();
         addChild(bg);

         _title = makeText(title, 11, 0xffffff, 8, 4, 230, false);
         addChild(_title);

         _status = makeText("wait", 11, 0xffff99, 8, 36, 230, false);
         _status.name = "status";
         addChild(_status);

         var frame:Shape = new Shape();
         frame.graphics.lineStyle(1, 0x9ec8f0);
         frame.graphics.drawRect(7, 55, viewW + 1, viewH + 1);
         addChild(frame);

         viewport = new Sprite();
         viewport.name = id + "_view";
         viewport.x = 8;
         viewport.y = 56;
         var clip:Shape = new Shape();
         clip.graphics.beginFill(0x0d2a52);
         clip.graphics.drawRect(0, 0, viewW, viewH);
         clip.graphics.endFill();
         viewport.addChild(clip);
         addChild(viewport);

         // Stroke sits on the panel, not in the viewport, so it does
         // not change the viewport pixels used for the clip check.
         outline = new Shape();
         outline.name = id + "_outline";
         outline.x = viewport.x;
         outline.y = viewport.y;
         addChild(outline);
      }

      public function setStatus(text:String, color:uint):void
      {
         _status.text = text;
         _status.textColor = color;
         if (text.indexOf("PASS") == 0 || text.indexOf("FAIL") == 0) trace(caseId + ": " + text);
      }

      public function makeBlock(name:String, w:Number, h:Number, color:uint, cached:Boolean, glow:Boolean):Sprite
      {
         var s:Sprite = new Sprite();
         s.name = name;
         var body:Shape = new Shape();
         body.graphics.beginFill(color);
         body.graphics.drawRect(0, 0, w, h);
         body.graphics.endFill();
         var band:uint = (color & 0xfefefe) >> 1;
         var by:Number = 16;
         while (by < h)
         {
            body.graphics.beginFill(band, 1);
            body.graphics.drawRect(0, by, w, 8);
            body.graphics.endFill();
            by += 24;
         }
         s.addChild(body);
         if (glow)
            s.filters = [new GlowFilter(0xffffff, 1, 12, 12, 1.4, 1)];
         if (cached)
            s.cacheAsBitmap = true;
         return s;
      }

      public function makeMask(name:String, w:Number, h:Number, cached:Boolean):Sprite
      {
         var s:Sprite = new Sprite();
         s.name = name;
         var body:Shape = new Shape();
         // Fill is only used as the mask silhouette.
         body.graphics.beginFill(0xffffff, 1);
         body.graphics.drawRect(0, 0, w, h);
         body.graphics.endFill();
         s.addChild(body);
         if (cached)
            s.cacheAsBitmap = true;
         return s;
      }

      public function captureA():void
      {
         if (_shotA)
            _shotA.dispose();
         _shotA = new BitmapData(_viewW, _viewH, true, 0);
         _shotA.draw(viewport);
         if (isEmptyCapture(_shotA))
         {
            emptyCapture = true;
            clipPassed = false;
            setStatus("FAIL empty capture", 0xff8888);
            return;
         }
         checkClip(_shotA);
      }

      public function forceRecache(target:DisplayObject):void
      {
         var c:DisplayObjectContainer = target as DisplayObjectContainer;
         if (c)
         {
            var i:int;
            for (i = 0; i < c.numChildren; i++)
               forceRecache(c.getChildAt(i));
         }
         if (target.cacheAsBitmap)
         {
            target.cacheAsBitmap = false;
            target.cacheAsBitmap = true;
         }
         if (target.filters && target.filters.length)
         {
            var f:Array = target.filters;
            target.filters = [];
            target.filters = f;
         }
      }

      public function captureAndCompare():void
      {
         var shotB:BitmapData = new BitmapData(_viewW, _viewH, true, 0);
         shotB.draw(viewport);
         if (isEmptyCapture(shotB) || isEmptyCapture(_shotA))
            emptyCapture = true;
         if (!_shotA || _shotA.width != shotB.width || _shotA.height != shotB.height)
            diffPixels = -1;
         else
            diffPixels = countDiff(_shotA, shotB);
         var recachePassed:Boolean = !emptyCapture && diffPixels == 0;
         passed = !emptyCapture && clipPassed && recachePassed;
         compared = true;
         setStatus(statusLine(recachePassed), (passed ? 0x88ff88 : 0xff8888));
         shotB.dispose();
      }

      public function checkClip(shot:BitmapData):void
      {
         var clip:Rectangle = clipRect();
         if (!clip)
         {
            clipLeaks = -1;
            clipPassed = false;
            setStatus("FAIL no clip rect", 0xff8888);
            return;
         }
         // Soft glow on a cached owner can spill past the clip edge.
         clip.inflate(16, 16);
         var n:int = 0;
         var x:int;
         var y:int;
         for (y = 0; y < shot.height; y++)
         {
            for (x = 0; x < shot.width; x++)
            {
               var p:uint = shot.getPixel32(x, y);
               if ((p >> 24) < 200)
                  continue;
               if (x < clip.left || x >= clip.right || y < clip.top || y >= clip.bottom)
                  n++;
            }
         }
         clipLeaks = n;
         clipPassed = n == 0;
         if (clipPassed)
            setStatus("clip 0 leaks", 0xffff99);
         else
            setStatus("FAIL clip " + n + " leaks", 0xff8888);
      }


      public function updateOutline():void
      {
         var r:Rectangle = clipRect();
         outline.graphics.clear();
         if (!r)
            return;
         outline.graphics.lineStyle(1, 0xffee66, 1);
         outline.graphics.drawRect(r.x, r.y, r.width, r.height);
      }

      public function clipRect():Rectangle
      {
         if (masker)
            return masker.getBounds(viewport);
         if (outer && outer.scrollRect)
            return new Rectangle(outer.x, outer.y, outer.scrollRect.width, outer.scrollRect.height);
         return null;
      }

      private function statusLine(recachePassed:Boolean):String
      {
         if (emptyCapture)
            return "FAIL empty capture";
         var clipPart:String = clipPassed ? "clip 0" : ("clip " + clipLeaks);
         var recachePart:String;
         if (recachePassed)
            recachePart = "recache 0";
         else
            recachePart = "recache " + diffPixels;
         if (passed)
            return "PASS " + clipPart + ", " + recachePart;
         return "FAIL " + clipPart + ", " + recachePart;
      }

      // A viewport filled only with its background has no visible content.
      private function isEmptyCapture(shot:BitmapData):Boolean
      {
         if (!shot)
            return true;
         var x:int;
         var y:int;
         var bg:uint = 0xff0d2a52;
         for (y = 0; y < shot.height; y++)
         {
            for (x = 0; x < shot.width; x++)
            {
               var p:uint = shot.getPixel32(x, y);
               if (p != bg && (p >> 24) != 0)
                  return false;
            }
         }
         return true;
      }

      private function countDiff(a:BitmapData, b:BitmapData):int
      {
         var n:int = 0;
         var x:int;
         var y:int;
         for (y = 0; y < a.height; y++)
         {
            for (x = 0; x < a.width; x++)
            {
               if (a.getPixel32(x, y) != b.getPixel32(x, y))
                  n++;
            }
         }
         return n;
      }

      private function makeText(text:String, size:int, color:uint, x:Number, y:Number, w:Number, wrap:Boolean):TextField
      {
         var tf:TextField = new TextField();
         tf.defaultTextFormat = new TextFormat("_sans", size, color, true);
         tf.text = text;
         tf.x = x;
         tf.y = y;
         tf.width = w;
         tf.height = 32;
         tf.multiline = wrap;
         tf.wordWrap = wrap;
         tf.selectable = false;
         tf.mouseEnabled = false;
         return tf;
      }
   }
}
