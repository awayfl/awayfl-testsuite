package
{
   import flash.display.Bitmap;
   import flash.display.BitmapData;
   import flash.display.Shape;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.text.TextField;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFormat;

   /**
    * A script mask that is a child of the stage (outside the drawn
    * object's subtree) used while BitmapData.draw captures a source
    * that is not the stage root.
    *
    * Row 1: mask at its first pose. Row 2: a second copy with the mask
    * offset and rotated further, so a wrong mask matrix is obvious.
    * In each row: on-stage render, draw(content), draw(parent).
    *
    * Content is an asymmetric striped block with a cyan triangle on
    * the right and a magenta square at the top-left. The mask is a
    * right-pointing chevron, also rotated.
    */
   public class StageMaskDrawTest extends Sprite
   {
      public var frame:int = 0;
      public var phase:String = "init";
      public var maskA:Shape;
      public var parentA:Sprite;
      public var contentA:Sprite;
      public var maskB:Shape;
      public var parentB:Sprite;
      public var contentB:Sprite;

      private static const PW:int = 333;
      private static const PH:int = 310;

      public function StageMaskDrawTest()
      {
         makePanel(0, 0, "1  on-stage  (mask on stage)");
         makePanel(PW, 0, "2  BitmapData.draw(content)");
         makePanel(PW * 2, 0, "3  BitmapData.draw(parent)");
         makePanel(0, PH, "4  on-stage, mask offset");
         makePanel(PW, PH, "5  draw(content), mask offset");
         makePanel(PW * 2, PH, "6  draw(parent), mask offset");

         var a:Object = makePair("A", 28, 62, 16, 0, 0, 0);
         parentA = a.parent;
         contentA = a.content;
         maskA = a.mask;

         var b:Object = makePair("B", 28, 62 + PH, 16, 36, 28, 18);
         parentB = b.parent;
         contentB = b.content;
         maskB = b.mask;

         addEventListener(Event.ENTER_FRAME, onFrame);
      }

      private function makePair(tag:String, px:Number, py:Number, prot:Number, maskDx:Number, maskDy:Number, maskDrot:Number):Object
      {
         var p:Sprite = new Sprite();
         p.name = "parent" + tag;
         p.x = px;
         p.y = py;
         p.rotation = prot;
         addChild(p);

         var c:Sprite = new Sprite();
         c.name = "content" + tag;
         c.x = 10;
         c.y = 8;
         stripes(c);
         p.addChild(c);

         var m:Shape = maskShape();
         m.name = "mask" + tag;
         // Stage space, over the parent, plus the extra offset on row 2.
         m.x = px + 40 + maskDx;
         m.y = py + 20 + maskDy;
         m.rotation = 22 + maskDrot;

         if (stage)
            stage.addChild(m);
         else
            addChild(m);

         c.mask = m;

         return { parent: p, content: c, mask: m };
      }

      private function stripes(s:Sprite):void
      {
         var g:* = s.graphics;
         var i:int;
         for (i = 0; i < 10; i++)
         {
            g.beginFill(i % 2 ? 0xF2C230 : 0xE04848);
            g.drawRect(i * 18, 0, 18, 150);
            g.endFill();
         }
         g.beginFill(0x2EE0E0);
         g.moveTo(180, 20);
         g.lineTo(230, 75);
         g.lineTo(180, 130);
         g.endFill();
         g.beginFill(0xE020A0);
         g.drawRect(0, 0, 22, 22);
         g.endFill();
      }

      private function maskShape():Shape
      {
         var s:Shape = new Shape();
         var g:* = s.graphics;
         g.beginFill(0x000000);
         g.moveTo(0, 0);
         g.lineTo(90, 0);
         g.lineTo(130, 45);
         g.lineTo(90, 90);
         g.lineTo(0, 90);
         g.lineTo(30, 45);
         g.lineTo(0, 0);
         g.endFill();
         return s;
      }

      private function makePanel(x:Number, y:Number, label:String):void
      {
         var b:Shape = new Shape();
         b.graphics.beginFill(0x1B4F8F);
         b.graphics.drawRect(x + 3, y + 3, PW - 6, PH - 6);
         b.graphics.endFill();
         addChild(b);
         var tf:TextField = new TextField();
         tf.autoSize = TextFieldAutoSize.LEFT;
         tf.defaultTextFormat = new TextFormat("_sans", 11, 0xFFFFFF, true);
         tf.text = label;
         tf.x = x + 8;
         tf.y = y + 6;
         tf.selectable = false;
         addChild(tf);
      }

      private function onFrame(e:Event):void
      {
         frame++;
         if (frame == 2)
         {
            placeDraw(contentA, PW, 36);
            placeDraw(parentA, PW * 2, 36);
            placeDraw(contentB, PW, PH + 36);
            placeDraw(parentB, PW * 2, PH + 36);
            phase = "drawn";
         }
      }

      private function placeDraw(source:Sprite, x:Number, y:Number):void
      {
         var bmd:BitmapData = new BitmapData(PW - 16, PH - 44, true, 0x00000000);
         bmd.draw(source);
         var bmp:Bitmap = new Bitmap(bmd);
         bmp.x = x + 8;
         bmp.y = y;
         addChild(bmp);
      }
   }
}
