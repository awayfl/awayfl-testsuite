package
{
   import flash.display.Shape;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.events.MouseEvent;
   import flash.filters.ColorMatrixFilter;
   import flash.filters.GlowFilter;
   import flash.text.TextField;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFormat;
   import flash.text.TextFormatAlign;

   /**
    * Document class for cacheStaleChildTest.swf.
    * Stage 800x400, background 0x2266BB, 24 fps.
    *
    * Six cacheAsBitmap cards. Each card has a ColorMatrixFilter plus a
    * GlowFilter (so it renders through a filter cache). Children can
    * also have their own filter caches: the colour clip starts with a
    * ColorMatrixFilter, and the label / number have a GlowFilter. A
    * descendant cache is often first attached during the parent's own
    * first traverse; a build that recaches the parent in the middle of
    * that traverse can leave the child's first image empty, and a later
    * parent recache will keep compositing that empty image until hover
    * changes the pad size.
    *
    * Hover scales the card (1.1), which forces a recache on a build that
    * only recaches a cached parent when its pad or transform changes.
    *
    * Card 0 applies every content change before cacheAsBitmap is set
    * (control for late-update bugs). Cards 1-5 take their first cache
    * with placeholder or pre-final children, then apply a pad-unchanged
    * update 1-3 frames later. Card 4 leaves the number unfiltered for
    * the first cache and applies a ColorMatrixFilter on ENTER_FRAME 2,
    * so a descendant cache is attached after the parent is already
    * cached (pad size unchanged).
    */
   public class CacheStaleChildTest extends Sprite
   {
      private var _cards:Vector.<Card> = new Vector.<Card>();
      private var _frame:int = 0;
      private var _status:TextField;

      public function CacheStaleChildTest()
      {
         var title:TextField = makePlainText(
            "Hover a card to scale it. Correct: late updates (NEW GAME, numbers, " +
            "blue bar where the caption says so) are visible without hovering. " +
            "Broken: a child stays stale or missing (Sandbox, 0, a grey bar, or a blank label/number) until hover.",
            14, 0xffffff, 16, 8, 768, false);
         addChild(title);

         _status = makePlainText("waiting for first cache...", 12, 0xffff99, 16, 48, 768, false);
         addChild(_status);

         var captions:Array = [
            "before cache",
            "text only",
            "text + y",
            "frame only",
            "late filter",
            "text+y+frame"
         ];

         var i:int;
         for (i = 0; i < 6; i++)
         {
            var card:Card = buildCard(i, captions[i]);
            card.x = 70 + i * 125;
            card.y = 230;
            addChild(card);
            _cards.push(card);
         }

         addEventListener(Event.ENTER_FRAME, onEnterFrame);
      }

      private function onEnterFrame(e:Event):void
      {
         _frame++;
         var i:int;
         for (i = 0; i < _cards.length; i++)
         {
            var card:Card = _cards[i];
            if (card.applied)
               continue;
            if (card.updateAt > 0 && _frame >= card.updateAt)
            {
               applyContent(card, i);
               card.applied = true;
            }
         }
         if (_frame == 1)
            _status.text = "frame 1: first cache should have been taken for late-update cards";
         else if (_frame >= 4)
            _status.text = "frame " + _frame + ": late updates have been applied. Hover should not be required.";
      }

      private function identityColorMatrix():ColorMatrixFilter
      {
         return new ColorMatrixFilter([
            1, 0, 0, 0, 0,
            0, 1, 0, 0, 0,
            0, 0, 1, 0, 0,
            0, 0, 0, 1, 0
         ]);
      }

      private function buildCard(index:int, caption:String):Card
      {
         var card:Card = new Card();
         card.name = "card" + index;
         card.buttonMode = true;
         card.mouseChildren = false;

         var plate:Shape = new Shape();
         plate.graphics.beginFill(0xadadad);
         plate.graphics.drawRoundRect(-48, -78, 96, 120, 12, 12);
         plate.graphics.endFill();
         plate.graphics.beginFill(0xf0f0f0);
         plate.graphics.drawRoundRect(-44, -74, 88, 112, 10, 10);
         plate.graphics.endFill();
         card.addChild(plate);

         var face:FrameChild = new FrameChild();
         face.name = "color";
         face.x = -40;
         face.y = -70;
         face.gotoAndStop(1);
         face.filters = [identityColorMatrix()];
         card.addChild(face);
         card.face = face;

         var label:TextField = makeCardText("", 14, 0xffffff, 92);
         label.name = "txtTitle";
         label.x = -46;
         label.y = -48;
         label.filters = [new GlowFilter(0x000000, 1, 4, 4, 26.59, 1)];
         card.addChild(label);
         card.label = label;
         card.labelY = label.y;

         var num:TextField = makeCardText("", 22, 0x00ff00, 80);
         num.name = "txtSlot";
         num.x = -40;
         num.y = 18;
         card.addChild(num);
         card.num = num;

         // Extra filtered children, already in the tree for the first
         // cache, so more than one descendant cache is attached during
         // the parent's first traverse. Empty, so they do not change
         // what the card should show.
         var extra1:TextField = makeCardText("", 10, 0xffffff, 80);
         extra1.name = "txtStoryGoal";
         extra1.x = -40;
         extra1.y = -20;
         extra1.filters = [new GlowFilter(0x000000, 1, 3, 3, 12, 1)];
         card.addChild(extra1);

         var extra2:TextField = makeCardText("", 10, 0xffffff, 80);
         extra2.name = "txtCash";
         extra2.x = -40;
         extra2.y = -6;
         extra2.filters = [new GlowFilter(0x000000, 1, 3, 3, 12, 1)];
         card.addChild(extra2);

         var cap:TextField = makePlainText(caption, 10, 0xddffff, -48, 58, 96, true);
         card.addChild(cap);

         // Modes: which late update to apply, and what the first cache sees.
         card.updateAt = 0;
         card.applied = false;
         card.changeText = false;
         card.shiftY = false;
         card.changeFrame = false;
         card.tint = false;
         card.lateFilter = false;

         if (index == 0)
         {
            // Control: everything final before the cache is enabled.
            num.filters = [new GlowFilter(0x333333, 1, 3, 3, 30, 2)];
            card.changeText = true;
            card.shiftY = true;
            card.changeFrame = true;
            applyContent(card, index);
            card.applied = true;
         }
         else if (index == 1)
         {
            // First cache with placeholder text; then rewrite text only.
            label.text = "Sandbox";
            num.text = "0";
            num.filters = [new GlowFilter(0x333333, 1, 3, 3, 30, 2)];
            card.changeText = true;
            card.updateAt = 2;
         }
         else if (index == 2)
         {
            label.text = "Sandbox";
            num.text = "0";
            num.filters = [new GlowFilter(0x333333, 1, 3, 3, 30, 2)];
            card.changeText = true;
            card.shiftY = true;
            card.updateAt = 2;
         }
         else if (index == 3)
         {
            // First cache already has final text; only the same-size
            // frame-child changes (grey bar -> blue bar). Nested filter
            // caches are already in the tree, which is the mid-render
            // attach path.
            label.text = "NEW GAME";
            num.text = String(index + 1);
            num.filters = [new GlowFilter(0x333333, 1, 3, 3, 30, 2)];
            card.changeFrame = true;
            card.updateAt = 2;
         }
         else if (index == 4)
         {
            // First cache already has final text, but the number has no
            // filter yet. ENTER_FRAME 2 applies a ColorMatrixFilter
            // (no pad growth) so a descendant cache is first attached
            // after the parent image exists.
            label.text = "NEW GAME";
            num.text = String(index + 1);
            card.lateFilter = true;
            card.updateAt = 2;
         }
         else if (index == 5)
         {
            // Closest to a slot-card rewrite: placeholder text, then
            // text + y shift + gotoAndStop, all inside the existing pad.
            label.text = "Sandbox";
            num.text = "0";
            num.filters = [new GlowFilter(0x333333, 1, 3, 3, 30, 2)];
            card.changeText = true;
            card.shiftY = true;
            card.changeFrame = true;
            card.updateAt = 2;
         }

         card.cacheAsBitmap = true;
         card.filters = [identityColorMatrix(), new GlowFilter(0x000000, 1, 7, 7, 12, 1)];

         card.addEventListener(MouseEvent.ROLL_OVER, onOver);
         card.addEventListener(MouseEvent.ROLL_OUT, onOut);
         return card;
      }

      private function applyContent(card:Card, index:int):void
      {
         var label:TextField = card.label;
         var num:TextField = card.num;
         var face:FrameChild = card.face;

         if (card.changeFrame)
            face.gotoAndStop(2);

         if (card.changeText)
         {
            label.text = "NEW GAME";
            num.text = String(index + 1);
         }

         if (card.shiftY)
            label.y = card.labelY + 20;

         if (card.tint)
         {
            face.filters = [new ColorMatrixFilter([
               0.3, 0.6, 0.1, 0, 20,
               0.3, 0.6, 0.1, 0, 20,
               0.3, 0.6, 0.1, 0, 20,
               0, 0, 0, 1, 0
            ])];
         }

         if (card.lateFilter)
         {
            // ColorMatrixFilter does not grow the pad, so a build that
            // only recaches when pad size changes will miss this attach.
            num.filters = [identityColorMatrix()];
         }
      }

      private function onOver(e:MouseEvent):void
      {
         var card:Sprite = e.currentTarget as Sprite;
         card.scaleX = 1.1;
         card.scaleY = 1.1;
      }

      private function onOut(e:MouseEvent):void
      {
         var card:Sprite = e.currentTarget as Sprite;
         card.scaleX = 1;
         card.scaleY = 1;
      }

      private function makeCardText(text:String, size:int, color:uint, width:Number):TextField
      {
         var tf:TextField = new TextField();
         tf.defaultTextFormat = new TextFormat("_sans", size, color, true, null, null, null, null, TextFormatAlign.CENTER);
         tf.width = width;
         tf.height = size + 10;
         tf.multiline = false;
         tf.wordWrap = false;
         tf.selectable = false;
         tf.mouseEnabled = false;
         tf.text = text;
         return tf;
      }

      private function makePlainText(text:String, size:int, color:uint, x:Number, y:Number, width:Number, center:Boolean):TextField
      {
         var tf:TextField = new TextField();
         var align:String = center ? TextFormatAlign.CENTER : TextFormatAlign.LEFT;
         tf.defaultTextFormat = new TextFormat("_sans", size, color, false, null, null, null, null, align);
         tf.x = x;
         tf.y = y;
         tf.width = width;
         tf.height = center ? size + 6 : 36;
         tf.multiline = !center;
         tf.wordWrap = !center;
         tf.selectable = false;
         tf.mouseEnabled = false;
         tf.autoSize = center ? TextFieldAutoSize.NONE : TextFieldAutoSize.LEFT;
         tf.text = text;
         return tf;
      }
   }
}
