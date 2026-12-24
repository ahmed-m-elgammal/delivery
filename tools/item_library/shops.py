import json,glob,collections,re
import os
DATA=os.environ.get('LIB_DATA','/tmp/cat/x')
WORK=os.environ.get('LIB_WORK','/tmp/cat/work')
OUT=os.environ.get('LIB_OUT','/tmp/cat/out')

def norm_ar(s):
    if not s: return ''
    s=re.sub('[\u064B-\u0652\u0670\u0640]','',s)
    s=s.replace('أ','ا').replace('إ','ا').replace('آ','ا').replace('ى','ي').replace('ة','ه').replace('ؤ','و').replace('ئ','ي')
    s=re.sub(r'\s+',' ',s).strip()
    return s

GROCERY=['ماركت','سوبر ماركت','سوبرماركت','هايبر','هايبر ماركت','بقاله','مواد غذائيه','سلع غذائيه','منتجات غذائيه','منتجات و سلع غذائيه','اغذيه']
DAIRY=['البان','منتجات البان','منتجات الالبان','منتجات البان','جبن','جبne','زبادي','لبن','راب','ميلك']
BUTCHER=['جزاره','جزار','لحوم','دواجن','فراخ','مصنعات','طيور','اسماك','ماكولات بحريه','بتلو','كوارع']
PRODUCE=['فاكهه','فواكه','خضروات','خضار','فكهاني','فريش']
BAKERY=['مخبوزات','مخبز','معجنات','كرواسون','توست']
CAFE=['قهوه','كافيه','كافي','اسبريسو','مشروبات ساخنه','بن']
ROASTERY=['محمصه','محمصات','مكسرات','تسالي','بهارات','عطاره','توابل','ياميش','عسل','طحينه','زيوت','بذور','حبوب']
SNACKS=['سناكس','حلويات','شيكولاته','شوكولاته','كاندي','حلوي','مقرمشات','بسكويت','ايس كريم','تسالي']
FROZEN=['مجمدات','مجمده','فروزن','مصنعات فراخ مجمده']
HOUSEHOLD=['منظفات','ورقيات','ادوات منزليه','منظف','صابون','مستلزمات منزليه','ادوات تجميل','عنايه بالبشره']
PHARMACY=['مستحضرات طبيه','تجميل','مستحضرات تجميل','عنايه شخصيه','سكين كير','مكياج','صيدليه','مكملات','عنايه']
JUICE=['عصائر','عصير','كوكتيل']
TOYS=['لعب اطفال','العاب','لعب']

SETS=[('grocery',GROCERY),('dairy',DAIRY),('butcher',BUTCHER),('produce',PRODUCE),('bakery',BAKERY),
      ('cafe',CAFE),('roastery',ROASTERY),('snacks',SNACKS),('frozen',FROZEN),('household',HOUSEHOLD),
      ('pharmacy',PHARMACY),('juice',JUICE),('toys',TOYS)]
TARGET={'grocery','dairy','roastery','snacks','frozen','household'}

def tokens(desc):
    return [t for t in re.split(r'[-–—,،&/|.]', desc) if t.strip()]

def match(tok):
    t=norm_ar(tok)
    hits=[]
    for name,words in SETS:
        for w in words:
            if w in t: hits.append(name); break
    return hits

shops=[]
for p in glob.glob(DATA+'/stores_catalog/stores/*/*.json'):
    shops.append(json.load(open(p)))

out=[]
for d in shops:
    desc=(d.get('description_ar') or '')
    name=norm_ar(d.get('name_ar') or '')
    toks=tokens(desc)
    order=[]
    for t in toks:
        for h in match(t):
            if h not in order: order.append(h)
    # name-level hints (shop calls itself market)
    name_hits=[]
    for w in ['ماركت','سوبر ماركت','سوبرماركت','هايبر','بقاله','اسواق']:
        if w in name: name_hits.append('grocery')
    if 'grocery' in name_hits and 'grocery' not in order: order.insert(0,'grocery')
    typ=None
    if order:
        # description decides: grocery first if declared anywhere, else first declared
        typ='grocery' if 'grocery' in order else order[0]
    else:
        # fall back to section content
        secs=[(c.get('name_ar') or '') for c in d['categories'] if (c.get('item_count') or 0)>0]
        cnt=collections.Counter()
        for s in secs:
            for h in match(s): cnt[h]+=1
        typ=cnt.most_common(1)[0][0] if cnt else 'other'
    out.append({'key':d['key'],'city':d['city'],'ar':d['name_ar'],'en':d['name_en'],'desc':desc,
                'items':d['item_count'],'secs':len([c for c in d['categories'] if (c.get('item_count') or 0)>0]),
                'type':typ,'order':order})

cnt=collections.Counter(o['type'] for o in out)
icnt=collections.Counter()
for o in out: icnt[o['type']]+=o['items']
print('type\tshops\titems')
for t,c in cnt.most_common(): print(f'{t:10} {c:4} {icnt[t]:8}')
sel=[o for o in out if o['type'] in TARGET]
print('selected shops',len(sel),'items',sum(o['items'] for o in sel))
json.dump(out,open(WORK+'/shops_classified.json','w'),ensure_ascii=False,indent=0)
print()
o2=sorted(out,key=lambda x:-x['items'])
print('TOP 40')
for x in o2[:40]:
    print(f"{x['type']:10} {x['items']:>6} {x['ar'][:24]:24} | {x['desc'][:60]:60} | {x['order']}")
print()
print('EMPTY DESC:',sum(1 for x in out if not x['desc'].strip()))
for x in out:
    if not x['desc'].strip(): print(f"  {x['type']:10} {x['items']:>6} {x['ar'][:30]}")
print()
print('OTHER:',[ (x['ar'],x['desc'],x['items']) for x in out if x['type']=='other'])
