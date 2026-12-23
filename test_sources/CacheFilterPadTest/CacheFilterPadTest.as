package
{
   import flash.display.Sprite;
   import flash.display.Shape;
   import flash.display.Graphics;
   import flash.filters.GlowFilter;
   import flash.filters.DropShadowFilter;
   import flash.events.Event;

   /**
    * Equivalent document class for cacheFilterPadTest.swf.
    * The published SWF is a timeline version of this display list
    * (see write_swf.py). Stage 550x400, background 0x2266BB.
    */
   public class CacheFilterPadTest extends Sprite
   {
      public var cabGlow:Sprite;
      public var cabScaled:Sprite;
      public var cabDeep:Sprite;
      public var cabShadow:Sprite;

      public function CacheFilterPadTest()
      {
         cabGlow = makeCachedParent("glowChild", 80, 40, 0xdc2828,
            [new GlowFilter(0xffffff, 1, 98, 98, 1.5, 1)]);
         cabGlow.name = "cabGlow";
         cabGlow.x = 120;
         cabGlow.y = 110;
         addChild(cabGlow);

         var scaledChild:Sprite = makeSprite("scaledChild", 160, 80, 0x28b43c,
            [new GlowFilter(0xffffff, 1, 80, 80, 1.4, 1)]);
         scaledChild.scaleX = 0.5;
         scaledChild.scaleY = 0.5;
         cabScaled = new Sprite();
         cabScaled.name = "cabScaled";
         cabScaled.addChild(scaledChild);
         cabScaled.cacheAsBitmap = true;
         cabScaled.x = 380;
         cabScaled.y = 110;
         addChild(cabScaled);

         var grandChild:Sprite = makeSprite("grandChild", 80, 40, 0x2850dc,
            [new GlowFilter(0xffffff, 1, 80, 80, 1.4, 1)]);
         var mid:Sprite = new Sprite();
         mid.name = "mid";
         mid.addChild(grandChild);
         cabDeep = new Sprite();
         cabDeep.name = "cabDeep";
         cabDeep.addChild(mid);
         cabDeep.cacheAsBitmap = true;
         cabDeep.x = 120;
         cabDeep.y = 280;
         addChild(cabDeep);

         cabShadow = makeCachedParent("shadowChild", 60, 30, 0xf0c828,
            [new DropShadowFilter(20, 45, 0x000000, 1, 16, 16, 1, 2)]);
         cabShadow.name = "cabShadow";
         cabShadow.x = 380;
         cabShadow.y = 280;
         addChild(cabShadow);

         addEventListener(Event.ENTER_FRAME, onEnterFrame);
      }

      private var bobFrame:int = 0;
      private static const BOB_FRAMES:int = 24;
      private static const BOB_AMP:Number = 20;

      private function onEnterFrame(e:Event):void
      {
         cabGlow.y = 110 + Math.sin(bobFrame * Math.PI * 2 / BOB_FRAMES) * BOB_AMP;
         bobFrame = (bobFrame + 1) % BOB_FRAMES;
      }

      private function makeSprite(childName:String, w:Number, h:Number, color:uint, filters:Array):Sprite
      {
         var shape:Shape = new Shape();
         var g:Graphics = shape.graphics;
         g.beginFill(color);
         g.drawRect(0, 0, w, h);
         g.endFill();
         var child:Sprite = new Sprite();
         child.name = childName;
         child.addChild(shape);
         child.filters = filters;
         return child;
      }

      private function makeCachedParent(childName:String, w:Number, h:Number, color:uint, filters:Array):Sprite
      {
         var parent:Sprite = new Sprite();
         parent.addChild(makeSprite(childName, w, h, color, filters));
         parent.cacheAsBitmap = true;
         return parent;
      }
   }
}
