package
{
   import flash.display.Bitmap;
   import flash.display.BitmapData;
   import flash.display.Graphics;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.filters.GlowFilter;
   import flash.geom.Matrix;
   import flash.text.TextField;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFormat;

   /**
    * A cache owner B contains a filtered child C, which itself contains
    * a cached child D. C is reached two ways in the same capture
    * hierarchy: as a descendant of B's cache, and as the root of a
    * direct BitmapData.draw(C). Local cache trees are looked up by
    * container in that hierarchy, so the two paths can share one tree
    * and the later path re-parents it.
    *
    * Six panels, held static after frame 4 so a screenshot is
    * deterministic. draw(B) runs first, then draw(C), then draw(B)
    * again. A second on-stage copy has B.cacheAsBitmap turned off and
    * back on.
    */
   public class CrossCaptureTest extends Sprite
   {
      public var nestB:Sprite;
      public var nestC:Sprite;
      public var nestD:Sprite;
      public var toggleB:Sprite;
      public var toggleC:Sprite;
      public var toggleD:Sprite;
      public var refC:Sprite;
      public var refD:Sprite;

      private var firstDrawB:Bitmap;
      private var secondDrawB:Bitmap;
      private var drawCAfterB:Bitmap;
      private var frames:int = 0;

      public function CrossCaptureTest()
      {
         makePanel(0, 0, 333, 360, "1  on-stage B(cab) > C(glow) > D(cab)");
         makePanel(333, 0, 333, 360, "2  draw(B) first");
         makePanel(666, 0, 334, 360, "3  draw(B) again, after draw(C)");
         makePanel(0, 360, 333, 360, "4  draw(C) after draw(B)");
         makePanel(333, 360, 333, 360, "5  stage: B cab off, then on (frame 3-4)");
         makePanel(666, 360, 334, 360, "6  on-stage C(glow) > D(cab) only");

         var n1:Object = makeNest("n1", 24, 44);
         nestB = n1.B; nestC = n1.C; nestD = n1.D;
         addChild(nestB);

         var n5:Object = makeNest("n5", 357, 404);
         toggleB = n5.B; toggleC = n5.C; toggleD = n5.D;
         addChild(toggleB);

         var n6:Object = makeNest("n6", 0, 0);
         // Panel 6 is C and D only: drop B, keep the same C/D offsets.
         refC = n6.C; refD = n6.D;
         refC.x = 690;
         refC.y = 404;
         addChild(refC);

         addEventListener(Event.ENTER_FRAME, onFrame);
      }

      private function onFrame(e:Event):void
      {
         frames++;
         if (frames == 2)
         {
            captureDraws();
         }
         else if (frames == 3)
         {
            toggleB.cacheAsBitmap = false;
         }
         else if (frames == 4)
         {
            toggleB.cacheAsBitmap = true;
            removeEventListener(Event.ENTER_FRAME, onFrame);
         }
      }

      private function captureDraws():void
      {
         var pad:Matrix = new Matrix();
         pad.translate(16, 16);

         var bd1:BitmapData = new BitmapData(200, 160, true, 0);
         bd1.draw(nestB, pad);
         firstDrawB = new Bitmap(bd1);
         firstDrawB.x = 357;
         firstDrawB.y = 44;
         addChild(firstDrawB);

         var bdC:BitmapData = new BitmapData(200, 160, true, 0);
         bdC.draw(nestC, pad);
         drawCAfterB = new Bitmap(bdC);
         drawCAfterB.x = 24;
         drawCAfterB.y = 404;
         addChild(drawCAfterB);

         var bd2:BitmapData = new BitmapData(200, 160, true, 0);
         bd2.draw(nestB, pad);
         secondDrawB = new Bitmap(bd2);
         secondDrawB.x = 690;
         secondDrawB.y = 44;
         addChild(secondDrawB);
      }

      private function makeNest(tag:String, x:Number, y:Number):Object
      {
         var B:Sprite = paintBox(tag + "B", 0x3366CC, 160, 120);
         B.cacheAsBitmap = true;
         B.x = x;
         B.y = y;

         var C:Sprite = paintBox(tag + "C", 0xFFCC00, 70, 50);
         C.filters = [new GlowFilter(0xFFFFFF, 1, 8, 8, 2, 1)];
         C.x = 20;
         C.y = 20;
         B.addChild(C);

         var D:Sprite = paintBox(tag + "D", 0x22AA66, 30, 20);
         D.cacheAsBitmap = true;
         D.x = 30;
         D.y = 20;
         C.addChild(D);

         return { B: B, C: C, D: D };
      }

      private function paintBox(name:String, color:uint, w:int, h:int):Sprite
      {
         var s:Sprite = new Sprite();
         s.name = name;
         var g:Graphics = s.graphics;
         g.beginFill(color);
         g.drawRect(0, 0, w, h);
         g.endFill();
         g.beginFill(0xFFFFFF);
         g.drawCircle(w / 3, h / 3, Math.min(w, h) / 6);
         g.endFill();
         return s;
      }

      private function makePanel(x:int, y:int, w:int, h:int, text:String):void
      {
         var bg:Sprite = new Sprite();
         bg.graphics.beginFill(0x1B4F8F);
         bg.graphics.drawRect(x + 6, y + 6, w - 12, h - 12);
         bg.graphics.endFill();
         addChild(bg);

         var tf:TextField = new TextField();
         tf.autoSize = TextFieldAutoSize.LEFT;
         tf.defaultTextFormat = new TextFormat("_sans", 13, 0xFFFFFF, true);
         tf.text = text;
         tf.x = x + 14;
         tf.y = y + 10;
         tf.selectable = false;
         addChild(tf);
      }
   }
}
