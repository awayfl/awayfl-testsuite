package
{
   import flash.display.DisplayObject;
   import flash.display.Shape;
   import flash.display.Sprite;
   import flash.text.TextField;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFormat;

   /**
    * Masks whose container lies outside the cache that renders the masked content.
    *
    * Eight cases laid out two per row. For each case the left panel is built
    * with cacheAsBitmap on, and the right panel is the identical structure with
    * caching off, as the expected render.
    *
    *  0 control: the mask is a child of the cached container, masking a sibling.
    *  1 the cached container itself is masked by a sibling of it in the parent.
    *  2 nested caches: the inner cached container is masked by a container that
    *    is outside both caches.
    *  3 nested caches: the mask is inside the outer cache, outside the inner one.
    *  4 a plain child inside a cache is masked by a container outside the cache.
    *  5 a plain child inside a cache is masked by a container in another branch
    *    of the same cache.
    *  6 as 2 with the mask itself cached (a bitmap mask).
    *  7 as 4 with the mask itself cached (a bitmap mask).
    *  8 the cached container is masked by a mask whose parent chain never
    *    reaches the stage (an orphan), after its width and height were read.
    *  9 as 8 with width and height read on the top of the orphan chain, not
    *    on the mask.
    *
    * Every container in a panel is positioned and rotated so that a mask taken
    * with only its local matrix lands in a visibly different place.
    */
   public class MaskSpanCacheTest extends Sprite
   {
      private static const PW:int = 250;
      private static const PH:int = 180;

      public function MaskSpanCacheTest()
      {
         for (var k:int = 0; k < 10; k++)
         {
            build(k, true);
            build(k, false);
         }
      }

      private function build(k:int, cached:Boolean):void
      {
         var col:int = k % 2;
         var row:int = int(k / 2);
         var tag:String = "c" + k + (cached ? "" : "_ref");
         var p:Sprite = new Sprite();
         p.name = tag + "_P";
         p.x = col * 500 + (cached ? 0 : PW);
         p.y = row * PH;
         addChild(p);
         bg(p, tag + (cached ? "  cached" : "  reference"));

         switch (k)
         {
            case 8:
            case 9:
            {
               var x8:Sprite = cont(p, tag + "_X", 20, 30, 8, cached);
               stripes(x8, tag + "_Y", 0, 0);
               var t8:Sprite = new Sprite();
               var mid8:Sprite = new Sprite();
               t8.x = p.x + 60;
               t8.y = p.y + 40;
               t8.rotation = 20;
               t8.scaleX = 1.3;
               mid8.x = 10;
               mid8.y = 20;
               mid8.rotation = 15;
               var m8:Shape = maskShape(mid8, tag + "_M", 15, 10);
               t8.addChild(mid8);
               // the bounds read builds nodes for the orphan before it is a mask
               var read:Number = (k == 8) ? m8.width + m8.height : t8.width + t8.height;
               x8.mask = m8;
               break;
            }
            case 0:
            {
               var x0:Sprite = cont(p, tag + "_X", 20, 30, 8, cached);
               var y0:Sprite = stripes(x0, tag + "_Y", 0, 0);
               var m0:Shape = maskShape(x0, tag + "_M", 30, 25);
               y0.mask = m0;
               break;
            }
            case 1:
            {
               var x1:Sprite = cont(p, tag + "_X", 20, 30, 8, cached);
               stripes(x1, tag + "_Y", 0, 0);
               var m1:Shape = maskShape(p, tag + "_M", 70, 60);
               m1.rotation = 15;
               x1.mask = m1;
               break;
            }
            case 2:
            case 6:
            {
               var o2:Sprite = cont(p, tag + "_Outer", 10, 20, 5, cached);
               var i2:Sprite = cont(o2, tag + "_Inner", 20, 15, 8, cached);
               stripes(i2, tag + "_Y", 0, 0);
               var m2:Shape = maskShape(p, tag + "_M", 80, 60);
               m2.rotation = 12;
               if (k == 6)
                  m2.cacheAsBitmap = cached;
               i2.mask = m2;
               break;
            }
            case 3:
            {
               var o3:Sprite = cont(p, tag + "_Outer", 10, 20, 5, cached);
               var i3:Sprite = cont(o3, tag + "_Inner", 20, 15, 8, cached);
               stripes(i3, tag + "_Y", 0, 0);
               var m3:Shape = maskShape(o3, tag + "_M", 70, 50);
               m3.rotation = 12;
               i3.mask = m3;
               break;
            }
            case 4:
            case 7:
            {
               var x4:Sprite = cont(p, tag + "_X", 20, 30, 8, cached);
               var c4:Sprite = new Sprite();
               c4.name = tag + "_Child";
               c4.x = 10;
               c4.y = 10;
               c4.rotation = 6;
               x4.addChild(c4);
               stripes(c4, tag + "_Y", 0, 0);
               var m4:Shape = maskShape(p, tag + "_M", 80, 60);
               m4.rotation = 12;
               if (k == 7)
                  m4.cacheAsBitmap = cached;
               c4.mask = m4;
               break;
            }
            case 5:
            {
               var x5:Sprite = cont(p, tag + "_X", 15, 25, 6, cached);
               var b1:Sprite = new Sprite();
               b1.name = tag + "_Br1";
               b1.x = 10;
               b1.y = 10;
               b1.rotation = 5;
               x5.addChild(b1);
               var c5:Sprite = new Sprite();
               c5.name = tag + "_Child";
               b1.addChild(c5);
               stripes(c5, tag + "_Y", 0, 0);
               var b2:Sprite = new Sprite();
               b2.name = tag + "_Br2";
               b2.x = 60;
               b2.y = 40;
               b2.rotation = 10;
               x5.addChild(b2);
               var m5:Shape = maskShape(b2, tag + "_M", 10, 5);
               c5.mask = m5;
               break;
            }
         }
      }

      private function cont(parent:Sprite, name:String, x:Number, y:Number, rot:Number, cached:Boolean):Sprite
      {
         var s:Sprite = new Sprite();
         s.name = name;
         s.x = x;
         s.y = y;
         s.rotation = rot;
         s.cacheAsBitmap = cached;
         parent.addChild(s);
         return s;
      }

      private function stripes(parent:Sprite, name:String, x:Number, y:Number):Sprite
      {
         var s:Sprite = new Sprite();
         s.name = name;
         s.x = x;
         s.y = y;
         var g:* = s.graphics;
         for (var i:int = 0; i < 10; i++)
         {
            g.beginFill(i % 2 ? 0xF2C230 : 0xE04848);
            g.drawRect(i * 16, 0, 16, 110);
            g.endFill();
         }
         parent.addChild(s);
         return s;
      }

      private function maskShape(parent:Sprite, name:String, x:Number, y:Number):Shape
      {
         var s:Shape = new Shape();
         s.name = name;
         s.x = x;
         s.y = y;
         s.graphics.beginFill(0x000000);
         s.graphics.moveTo(0, 0);
         s.graphics.lineTo(30, 0);
         s.graphics.lineTo(30, 50);
         s.graphics.lineTo(80, 50);
         s.graphics.lineTo(80, 80);
         s.graphics.lineTo(0, 80);
         s.graphics.endFill();
         parent.addChild(s);
         return s;
      }

      private function bg(p:Sprite, label:String):void
      {
         var b:Shape = new Shape();
         b.graphics.beginFill(0x1B4F8F);
         b.graphics.drawRect(3, 3, PW - 6, PH - 6);
         b.graphics.endFill();
         p.addChild(b);
         var tf:TextField = new TextField();
         tf.autoSize = TextFieldAutoSize.LEFT;
         tf.defaultTextFormat = new TextFormat("_sans", 11, 0xFFFFFF, true);
         tf.text = label;
         tf.x = 6;
         tf.y = 4;
         tf.selectable = false;
         p.addChild(tf);
      }
   }
}
