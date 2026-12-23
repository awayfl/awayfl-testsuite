package
{
   import flash.display.Graphics;
   import flash.display.Sprite;
   import flash.filters.BitmapFilter;
   import flash.filters.BevelFilter;
   import flash.filters.BlurFilter;
   import flash.filters.DropShadowFilter;
   import flash.filters.GlowFilter;
   import flash.text.TextField;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFormat;

   /**
    * Labelled panels of blur, glow, drop-shadow and bevel at a range
    * of blur sizes, distances and angles, each cacheAsBitmap, so a
    * pad-debug overlay can show the unpadded content and the padded
    * cache rect.
    */
   public class FilterPadTest extends Sprite
   {
      private static const PW:int = 200;
      private static const PH:int = 190;
      private static const BOX:int = 40;
      private static const TITLE_H:int = 40;

      private var _col:int = 0;
      private var _row:int = 0;
      private var _hasPanels:Boolean = false;
      private var _fmt:TextFormat;
      private var _fmtTitle:TextFormat;

      public function FilterPadTest()
      {
         _fmt = new TextFormat("_sans", 11, 0xffffff, false);
         _fmtTitle = new TextFormat("_sans", 14, 0xffffff, true);

         var title:TextField = label(
            "filterPadTest  ·  cyan = content bounds, magenta = padded cache  ·  quality 1",
            12, 8, _fmtTitle);
         title.width = 1300;
         addChild(title);

         heading("BlurFilter");
         panel("blur 8", new BlurFilter(8, 8, 1), 0x48c8ff);
         panel("blur 16", new BlurFilter(16, 16, 1), 0x48c8ff);
         panel("blur 32", new BlurFilter(32, 32, 1), 0x48c8ff);
         panel("blur 64", new BlurFilter(64, 64, 1), 0x48c8ff);
         panel("blur 98", new BlurFilter(98, 98, 1), 0x48c8ff);

         heading("GlowFilter outer");
         panel("glow out 8", new GlowFilter(0xffffff, 1, 8, 8, 2, 1, false), 0xdc2828);
         panel("glow out 16", new GlowFilter(0xffffff, 1, 16, 16, 2, 1, false), 0xdc2828);
         panel("glow out 32", new GlowFilter(0xffffff, 1, 32, 32, 2, 1, false), 0xdc2828);
         panel("glow out 64", new GlowFilter(0xffffff, 1, 64, 64, 2, 1, false), 0xdc2828);

         heading("GlowFilter inner");
         panel("glow in 8", new GlowFilter(0xffffff, 1, 8, 8, 2, 1, true), 0x2850dc);
         panel("glow in 16", new GlowFilter(0xffffff, 1, 16, 16, 2, 1, true), 0x2850dc);
         panel("glow in 32", new GlowFilter(0xffffff, 1, 32, 32, 2, 1, true), 0x2850dc);

         heading("DropShadowFilter d=20 b=12");
         shadow("ds 45", 20, 45);
         shadow("ds 135", 20, 135);
         shadow("ds 180", 20, 180);
         shadow("ds 225", 20, 225);
         shadow("ds 270", 20, 270);
         shadow("ds -45", 20, -45);
         shadow("ds d=-20 a=45", -20, 45);

         heading("BevelFilter outer d=16 b=8");
         bevel("bv out 45", 16, 45, "outer");
         bevel("bv out 135", 16, 135, "outer");
         bevel("bv out 180", 16, 180, "outer");
         bevel("bv out 225", 16, 225, "outer");
         bevel("bv out 270", 16, 270, "outer");
         bevel("bv out -45", 16, -45, "outer");

         heading("BevelFilter inner / full");
         bevel("bv in 45", 16, 45, "inner");
         bevel("bv in 180", 16, 180, "inner");
         bevel("bv full 45", 16, 45, "full");
         bevel("bv full 180", 16, 180, "full");
         bevel("bv full 225", 16, 225, "full");
         bevel("bv full -45", 16, -45, "full");
      }

      private function heading(text:String):void
      {
         if (_hasPanels && _col != 0)
            _row++;
         _col = 0;
         var h:TextField = label(text, 10, TITLE_H + _row * PH - 18, _fmtTitle);
         addChild(h);
      }

      private function shadow(name:String, distance:Number, angle:Number):void
      {
         panel(name, new DropShadowFilter(distance, angle, 0x000000, 1, 12, 12, 1, 1), 0xf0c828);
      }

      private function bevel(name:String, distance:Number, angle:Number, type:String):void
      {
         panel(name, new BevelFilter(distance, angle, 0xffffff, 1, 0x000000, 1, 8, 8, 1, 1, type), 0x28b43c);
      }

      private function panel(name:String, filter:BitmapFilter, color:uint):void
      {
         var p:Sprite = new Sprite();
         p.name = name;
         p.x = _col * PW;
         p.y = TITLE_H + _row * PH;
         addChild(p);

         var cap:TextField = label(name, 8, 2, _fmt);
         p.addChild(cap);

         var box:Sprite = new Sprite();
         box.name = name + "_box";
         var g:Graphics = box.graphics;
         g.beginFill(color);
         g.drawRect(-BOX / 2, -BOX / 2, BOX, BOX);
         g.endFill();
         box.x = PW / 2;
         box.y = 28 + (PH - 28) / 2;
         box.filters = [filter];
         box.cacheAsBitmap = true;
         p.addChild(box);
         _hasPanels = true;

         _col++;
         if (_col >= 7)
         {
            _col = 0;
            _row++;
         }
      }

      private function label(text:String, x:Number, y:Number, fmt:TextFormat):TextField
      {
         var t:TextField = new TextField();
         t.defaultTextFormat = fmt;
         t.autoSize = TextFieldAutoSize.LEFT;
         t.selectable = false;
         t.mouseEnabled = false;
         t.text = text;
         t.x = x;
         t.y = y;
         return t;
      }
   }
}
