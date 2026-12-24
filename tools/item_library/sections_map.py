import re

def norm_ar(s):
    if not s: return ''
    s=re.sub('[\u064B-\u0652\u0670\u0640]','',s)
    s=s.replace('أ','ا').replace('إ','ا').replace('آ','ا').replace('ى','ي').replace('ة','ه').replace('ؤ','و').replace('ئ','ي')
    s=re.sub(r'\s+',' ',s).strip()
    return s

# (id, ar, en, packaged_section, [ar keywords], [en keywords])
SECTIONS = [
 ('water_soft','مياه ومشروبات غازية','Water & soft drinks',1,
  ['مشروبات بارده','بارده','مشروبات','مياه','مياه معدنية','مياه طبيعية','مشروبات غازية','غازيه','كولا','سودا','مياه غازية','شويبس','سفن اب','بيبسي'],
  ['water','soft drink','soda','cola','carbonated']),
 ('juice','عصائر','Juices',1,['عصائر','عصير','كوكتيل','نكتار','شراب مركز','مشروب فواكه'],['juice','nectar','squash']),
 ('tea','شاي','Tea',1,['شاي','شاى','اكياس شاي'],['tea']),
 ('coffee','قهوة','Coffee',1,['قهوة','قهوه','نسكافيه','اسبريسو','بن ','بن وقهوة','كابتشينو','كافيه','كافي','نسكافيه','بن'],['coffee','nescafe','espresso','cappuccino']),
 ('instant','مشروبات سريعة التحضير وطاقة','Instant & energy drinks',1,
  ['مشروبات سريعة التحضير','مشروبات الطاقة','طاقة','بودرة مشروب','شوكولاتة بودرة','كاكاو','مشروبات الشعير','شعير','مشروبات بودرة','مشروب سريع'],
  ['instant','energy drink','powder drink','cocoa','malt','isotonic']),
 ('herbal','أعشاب ومشروبات ساخنة','Herbal drinks & infusions',1,
  ['ساخنه','مشروبات ساخنه','اعشاب','أعشاب','مشروبات اعشاب','ينسون','كركديه','حلبة','شاي اعشاب','مشروبات ساخنه','مشروبات ساخنة'],
  ['herbal','infusion','anise','hibiscus']),
 ('biscuit','بسكويت','Biscuits',1,['بسكويت','بسكوت','ويفر','بسكويت ويفر'],['biscuit','cookie','wafer']),
 ('chips','مقرمشات وشيبسي','Chips & crackers',1,
  ['رقائق بطاطس','شيبسي','شيبس','مقرمشات','مقرمشات منفوخة','كراكرز','سناكس','سناكس صحي','سناكس وبروتين','فيشار','فشار','مكسرات مقرمشة'],
  ['chips','crisps','cracker','snack','popcorn','puffs']),
 ('chocolate','شوكولاتة','Chocolate',1,['شوكولاتة','شيكولاته','شوكولاته','شيكولاتة','ألواح شوكولاتة','الواح شوكولاتة'],['chocolate','choco']),
 ('candy','حلويات وسكاكر','Candy & sweets',1,['حلوى ولبان','حلويات','حلوي','حلاوة','سكاكر','لبان','علكة','مصاصات','كاندي','جيلي','بونبون'],['candy','sweets','gum','jelly','lollipop']),
 ('cake','كيك وحلويات مغلفة','Packaged cakes',1,['كيك','كيك مغلف','كرواسون','تورتة','تورت','حلويات مغلفة','دونات'],['cake','croissant','doughnut','donut','muffin','tart']),
 ('bakery','مخبوزات وتوست','Bread & toast',1,['توست','مخبوزات','خبز','عيش','فينو','باتيه','معجنات'],['bread','toast','bakery','bun','pita']),
 ('icecream','آيس كريم','Ice cream',1,['ايس كريم','أيس كريم','مثلجات','جيلاتي','ايس كريم'],['ice cream','gelato','popsicle']),
 ('nuts','مكسرات وتسالي','Nuts & seeds',1,['مكسرات','تسالي','فستق','بندق','لب ','لوز','كاجو','سوداني','ياميش','بذور','حبوب وتسالي','محمصة'],['nuts','seeds','peanut','almond','cashew','pistachio','hazelnut']),
 ('dates','تمور','Dates',1,['تمور','تمر','بلح'],['dates','date']),
 ('honey','عسل ومربى وحلاوة','Honey, jam & halva',1,['عسل','مربى','مربي','حلاوة طحينية','طحينة','طحينه','دبس','قشطة حلويات'],['honey','jam','halva','tahini','molasses']),
 ('pasta','مكرونة ونودلز','Pasta & noodles',1,['مكرونة','مكرونه','نودلز','اندومي','شعرية','اسباجيتي','معكرونة','شوربة','شوربات'],['pasta','noodle','spaghetti','macaroni','soup']),
 ('rice','أرز وحبوب','Rice & grains',1,['ارز','أرز','حبوب','شوفان','كورن فليكس','حبوب افطار','فريك','برغل','كسكس'],['rice','grain','oats','corn flakes','cereal','bulgur','couscous']),
 ('legumes','بقوليات','Legumes & pulses',1,['بقوليات','فول','عدس','حمص','لوبيا','فاصوليا','ترمس','بسلة','فاصولياء'],['legume','lentil','bean','chickpea','fava']),
 ('flour','دقيق ومستلزمات حلويات','Flour & baking supplies',1,
  ['دقيق','مستلزمات الحلويات','مستلزمات حلويات','بيكنج','خميرة','بيكنج بودر','فانيليا','جيلاتين','كاسترد','مكسرات حلويات','سكر','محليات'],
  ['flour','baking','yeast','vanilla','gelatin','custard','sugar','sweetener']),
 ('oil','زيوت','Cooking oils',1,['زيوت','زيت','زيتون','زيت عباد الشمس','زيت ذرة'],['oil','olive oil','sunflower']),
 ('sauce','صلصات وكاتشب','Sauces & ketchup',1,['صلصات','صلصة','كاتشب','مايونيز','صوص','ماسترد','خل ','مستردة'],['sauce','ketchup','mayonnaise','mustard','vinegar','dressing']),
 ('spices','بهارات وتوابل','Spices & seasoning',1,['بهارات','توابل','خلطات','خلطات وتوابل','فلفل','كمون','كركم','قرفة','شطة','اعشاب مفردة','بهارات وأعشاب'],['spice','seasoning','pepper','cumin','turmeric','cinnamon','paprika']),
 ('canned','معلبات','Canned food',1,['معلبات','تونة','تونس','سردين','معلبة','معلب','فول مدمس','حمص معلبات','خضروات معلبة','مخللات','طرشي','زيتون مخلل'],['canned','tuna','sardine','pickles','olives']),
 ('frozen','مجمدات','Frozen food',1,['مجمدات','مجمد','مجمدة','فروزن','خضروات مجمدة','مصنعات فراخ مجمده','مصنعات لحوم مجمدة','بطاطس مجمدة','مجمده'],['frozen','rozen']),
 ('meat','لحوم ومصنعات','Processed meat & poultry',1,
  ['لحوم مصنعة','لانشون','بسطرمة','سجق','برجر','كفتة','مصنعات لحوم','دجاج','فراخ','مصنعات فراخ','لحوم','دواجن'],
  ['luncheon','sausage','burger','processed meat','chicken','poultry','meat']),
 ('dairy_milk','حليب وزبادي','Milk & yogurt',1,
  ['حليب','لبن','زبادي','زبادى','رايب','لبن رايب','مشروبات زبادي','زبادي ورايب','قشطة','قشده','كريمة','كريمه',
   'البان','ألبان','منتجات الالبان','منتجات الألبان','حليب والبان','جبن والبان','الالبان'],
  ['milk','yogurt','yoghurt','dairy drink','cream']),
 ('cheese','أجبان','Cheese',1,['جبن','جبنة','جبنه','اجبان','أجبان','مش','رومي','شيدر','موتزاريلا','كيري','مثلثات'],['cheese','mozzarella','cheddar','feta']),
 ('butter','زبدة وسمن','Butter & ghee',1,['زبدة','زبده','سمن','سمنة','سمنه','مارجرين'],['butter','ghee','margarine']),
 ('eggs','بيض','Eggs',1,['بيض'],['egg']),
 ('detergent','منظفات','Detergents',1,
  ['منظفات','مساحيق غسيل','مسحوق غسيل','صابون صحون','منظف ارضيات','منظف','كلور','مطهر','معطر','جل ملابس','سائل غسيل','منعم','ملمع','منظف زجاج'],
  ['detergent','cleaning','bleach','disinfectant','fabric softener','dishwash','floor cleaner','air freshener']),
 ('paper','ورقيات ومناديل','Paper & tissues',1,
  ['ورقيات','مناديل','مناديل مبللة','بكر تواليت','فوط مطبخ','منديل','ورق مطبخ','فويل واكياس','اكياس بلاستيك','فويل'],
  ['tissue','paper','napkin','foil','plastic bag','wipe']),
 ('household','أدوات منزلية','Household goods',1,
  ['أدوات منزلية','ادوات منزلية','مطبخ','أدوات مطبخ','بلاستيكيات','علب تخزين','مستلزمات منزلية','سلك','مواعين'],
  ['household','kitchen','storage','utensil']),
 ('personal','عناية شخصية','Personal care',1,
  ['شامبو','بلسم','صابون','معجون اسنان','فرشاة اسنان','مزيلات','مضادات العرق','عناية شخصية','سكين كير','غسول','كريم شعر','كريم بشرة','كريم مرطب','لوشن','حلاقة','شفرة','مناديل معطرة','صابون وجه','دش'],
  ['shampoo','conditioner','soap','toothpaste','deodorant','personal care','skin care','lotion','razor','body wash']),
 ('baby','حفاضات ومستلزمات أطفال','Baby & feminine care',1,
  ['حفاضات','فوط صحية','فوط','بامبرز','مستلزمات اطفال','رضاعات','حليب اطفال','مناديل اطفال'],
  ['diaper','sanitary','baby','pampers','nappy']),
 ('pets','مستلزمات حيوانات','Pet supplies',1,['حيوانات','اكل قطط','اكل كلاب','مستلزمات حيوانات','قطط','كلاب'],['pet','cat food','dog food']),
 ('stationery','أدوات مدرسية','Stationery',1,['ادوات مدرسية','أدوات مكتبية','ادوات مكتبيه','اقلام','كشاكيل','مدرسة'],['stationery','school','pen','notebook']),
 ('cosmetics','تجميل','Cosmetics & beauty',1,['مكياج','مستحضرات تجميل','تجميل','عطور','برفيوم','مزيل مكياج','ادوات تجميل','مناكير','ميك اب'],['cosmetics','makeup','perfume','beauty','nail']),
 ('medical','مستلزمات طبية ومكملات','Medical & supplements',1,['مستحضرات طبية','مكملات','فيتامين','مستلزمات طبية','كمامات','شاش','قطن'],['medical','supplement','vitamin','mask','cotton']),
 ('offers','عروض','Offers',0,['عروض','العروض','اوفار','تخفيضات','اوفر'],['offer','deal','bundle']),
 ('misc','متنوع','Various',0,
  ['متنوع','اصناف متنوعة','منوعات','غير مصنف','اخري','اخرى','مختلف','سلع اخري','اختبار'],
  ['various','misc','assorted','uncategorized','other']),
]

# extra keywords seen in the long tail of section names
EXTRA = {
 'spices': ['ملح','ملح طعام','بهارات انواع','توابل انواع','ملح ناعم'],
 'household': ['بطاريات','بطاريه','بطارية','مبيدات','مكافحة حشرات','اكياس قمامة','شموع','ولاعة'],
 'paper': ['اكياس قمامة'],
 'personal': ['فرش اسنان','فرشاة اسنان','شاور جيل','شاور جل','رغوة حمام','مزيل عرق','كريم شعر','زيت شعر','صابون سائل','ديتول','لايف بوي'],
 'detergent': ['مزيل بقع','منعم ملابس','ملمع','مطهر','كلور','اوكسى','اوكسي','فانيش'],
 'cake': ['بودينج','مهلبية','بسبوسة','حلويات شرقية'],
 'candy': ['مارشميلو','marshmallow','جيلي','بونبون','مصاصة'],
 'honey': ['منتجات قابلة للدهن','شوكولاتة قابلة للدهن','زبدة فول سوداني'],
 'instant': ['سريعة التحضير','نسكويك','مشروب ساخن'],
 'dairy_milk': ['لبن بودرة','حليب بودرة','زبادي يوناني'],
 'meat': ['دومتى','دومتي','لانشون','بسطرمة'],
 'chocolate': ['نسلة','نستله','كادبري','كادبوري','جالاكسي','كيت كات','سنيكرز','توبليرون','كيندر','ليندت'],
 'rice': ['كيلوجز','كيلوج','جرانولا'],
}
for _sid, _kws in EXTRA.items():
    for _i, _t in enumerate(SECTIONS):
        if _t[0]==_sid:
            _ar=list(_t[4]); _en=list(_t[5])
            for _k in _kws:
                (_en if _k.isascii() else _ar).append(_k)
            SECTIONS[_i]=(_t[0],_t[1],_t[2],_t[3],_ar,_en)
            break

# brands that appear as their own section names
BRAND_SECTION = {
 'بيبسي':'water_soft','كوكاكولا':'water_soft','سبرايت':'water_soft','فانتا':'water_soft','شويبس':'water_soft',
 'ميراندا':'water_soft','ريد بُل':'instant','ريد بول':'instant','شتايس':'water_soft',
 'كادبري':'chocolate','كادبوري':'chocolate','جالاكسي':'chocolate','كيت كات':'chocolate','سنيكرز':'chocolate',
 'توبليرون':'chocolate','كيندر':'chocolate','ليندت':'chocolate','نستله':'chocolate','نسلة':'chocolate','ماكنرو':'chocolate',
 'كيلوجز':'rice','كيلوج':'rice','نستلة':'rice','سيريلاك':'rice',
 'اوكسى':'detergent','اوكسي':'detergent','فانيش':'detergent','كلوروكس':'detergent','برسيل':'detergent','اريال':'detergent',
 'ديتول':'personal','لايف بوي':'personal','دوف':'personal','نيفيا':'personal','هاي هير':'personal',
 'دومتى':'meat','دومتي':'meat','حلواني':'meat','فارم فريتس':'frozen','جيهان':'frozen',
 'بيبسيكو':'chips','شيبسي':'chips','دوريتوس':'chips','تسالي':'nuts',
}

def _kw_hit(kw, text):
    kw=kw.strip()
    if not kw: return False
    if len(kw)<=4 and ' ' not in kw:
        # A short keyword has to be a word of its own, at four characters as
        # RULES.md says: لبان (gum) is not inside البان (dairy), which is what
        # put milk and cheese on the candy shelf. A leading ال is the same word
        # with the article on it, so البيض is بيض and العسل is عسل.
        body=r'(?:ال)?'+re.escape(kw)
        return re.search(r'(?:^|[\s\-/,،\.\(\)])'+body+r'(?:$|[\s\-/,،\.\(\)0-9])', text) is not None
    return kw in text

def match_section(name_ar, name_en):
    na=norm_ar(name_ar or '')
    for b,sid in BRAND_SECTION.items():
        if norm_ar(b) in na:
            return sid
    a=norm_ar(name_ar or ''); e=(name_en or '').lower()
    best=None; bestscore=0; bestlen=0
    for sid,ar,en,pk,akws,ekws in SECTIONS:
        score=0; longest=0
        for k in akws:
            kn=norm_ar(k)
            if kn and _kw_hit(kn,a):
                score+=1; longest=max(longest,len(kn))
        for k in ekws:
            if k and _kw_hit(k,e):
                score+=1; longest=max(longest,len(k))
        if score and (score,longest)>=(bestscore,bestlen):
            if score>bestscore or longest>bestlen:
                best=sid; bestscore=score; bestlen=longest
    return best or 'misc'
