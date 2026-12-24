import os
import collections, json, re, statistics, sys, csv
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from sections_map import SECTIONS, match_section, norm_ar
import os
DATA=os.environ.get('LIB_DATA','/tmp/cat/x')
WORK=os.environ.get('LIB_WORK','/tmp/cat/work')
OUT=os.environ.get('LIB_OUT','/tmp/cat/out')

SEC_NAME={s[0]:(s[1],s[2]) for s in SECTIONS}
SEC_PACK={s[0]:s[3] for s in SECTIONS}

AR_DIGITS=str.maketrans('٠١٢٣٤٥٦٧٨٩','0123456789')
def ascii_digits(s): return s.translate(AR_DIGITS)

UNIT_CANON=[('كيلوجرام','كجم'),('كيلو جرام','كجم'),('كيلو','كجم'),('كجم','كجم'),('كج','كجم'),
            ('جرامات','جم'),('جرام','جم'),('جم','جم'),('غرام','جم'),
            ('مللي لتر','مل'),('ملل','مل'),('ملي','مل'),('مل','مل'),
            ('لترات','لتر'),('لتر','لتر'),
            ('اكياس','كيس'),('كيس','كيس'),
            ('عبوة','علبة'),('عبوه','علبة'),('علب','علبة'),('علبة','علبة'),('علبه','علبة'),
            ('قطع','قطعة'),('قطعه','قطعة'),('قطعة','قطعة'),('حبات','حبة'),('حبه','حبة'),('حبة','حبة'),
            ('برطمان','برطمان'),('زجاجة','زجاجة'),('زجاجه','زجاجة'),('باكت','باكت'),('باكيت','باكيت'),
            ('صندوق','صندوق'),('كرتونة','كرتونة'),('كرتونه','كرتونة'),('شريط','شريط'),('لفة','لفة'),('لفه','لفة'),
            ('دستة','دستة'),('عدد','عدد'),('رول','رول'),('كوب','كوب')]
UNIT_RE=re.compile(r'(\d+(?:[.,]\d+)?)\s*(كيلوجرام|كيلو جرام|كيلو|كجم|كج|جرامات|جرام|جم|غرام|مللي لتر|ملل|ملي|مل|لترات|لتر|اكياس|كيس|عبوة|عبوه|علب|علبة|علبه|قطع|قطعه|قطعة|حبات|حبه|حبة|برطمان|زجاجة|زجاجه|باكت|باكيت|صندوق|كرتونة|كرتونه|شريط|لفة|لفه|دستة|عدد|رول|كوب)(?![^\s\d])')
EN_UNIT_RE=re.compile(r'(\d+(?:[.,]\d+)?)\s*(kg|kgs|g|gm|gms|gr|ml|l|lt|ltr|oz|pcs|pc|pack|packs)\b', re.I)

def canon_unit(u):
    u=norm_ar(u)
    for k,v in UNIT_CANON:
        if u==norm_ar(k): return v
    return u

def size_tokens(ar,en):
    a=ascii_digits(ar or ''); e=en or ''
    out=[]
    for m in UNIT_RE.finditer(a):
        out.append(m.group(1).replace(',','.')+canon_unit(m.group(2)))
    if not out:
        for m in EN_UNIT_RE.finditer(e):
            out.append(m.group(1).replace(',','.')+m.group(2).lower())
    return out

PUNCT=re.compile(r'[\.\,\،\-\_\/\\\(\)\[\]\{\}\|\+\*#@!?؟:;"\'’‘“”~^%&]')
def base_key(ar):
    a=ascii_digits(norm_ar(ar))
    a=UNIT_RE.sub(' ',a)
    a=EN_UNIT_RE.sub(' ',a)
    a=PUNCT.sub(' ',a)
    a=re.sub(r'\s+','',a)
    return a

FRESH=['طازج','طازة','مشوي','مشوية','مطهو','وجبة','ساندوتش','سندوتش','سلطة','سلطات','طبق','فطار','غداء','عشاء','مخلل طازج']
def is_fresh(ar,en):
    a=norm_ar(ar or ''); e=(en or '').lower()
    for w in FRESH:
        if norm_ar(w) in a: return True
    for w in ['fresh','grilled','cooked','meal','sandwich','salad']:
        if w in e: return True
    return False

JUNK_EN=re.compile(r'^[\s\.\-\_]*$')
AR_CH=re.compile(r'[\u0600-\u06FF]')
def en_is_junk(en, ar):
    e=(en or '').strip()
    if not e: return 'empty'
    if JUNK_EN.match(e): return 'dot'
    if AR_CH.search(e): return 'arabic'
    if norm_ar(e)==norm_ar(ar): return 'same'
    return ''

FLAV=[('سوداني','peanut'),('فول سوداني','peanut'),('فراول','strawberr'),('خوخ','peach'),('مانج','mango'),('شوكولات','chocolat'),
      ('فانيليا','vanilla'),('كراميل','caramel'),('ليمون','lemon'),('برتقال','orange'),('تفاح','apple'),
      ('عنب','grape'),('جواف','guava'),('بطيخ','watermelon'),('كيوي','kiwi'),('اناناس','pineapple'),
      ('بندق','hazelnut'),('لوز','almond'),('فستق','pistachio'),('جبن','cheese'),('كاتشب','ketchup'),
      ('شطة','chili'),('شطه','chili'),('ملح','salt'),('عسل','honey'),('نعنع','mint'),('نعناع','mint'),
      ('قرفة','cinnamon'),('قرفه','cinnamon'),('تونة','tuna'),('تونه','tuna'),('دجاج','chicken'),
      ('فراخ','chicken'),('لحم','meat'),('بيض','egg'),('شوفان','oats'),('فول','fava'),('جبنة','cheese'),
      ('فشار','corn'),('ذرة','corn'),('ذره','corn'),('زيتون','olive')]

def flavor_set_ar(a):
    a=norm_ar(a).replace('فول سوداني','سوداني'); s=set()
    for ar,en in FLAV:
        if norm_ar(ar) in a: s.add(en)
    return s
def flavor_set_en(e):
    e=(e or '').lower().replace('peanut','peanut').replace('popcorn','corn'); s=set()
    for ar,en in FLAV:
        if en in e: s.add(en)
    return s

def similarity(a,b):
    from difflib import SequenceMatcher
    return SequenceMatcher(None,a.lower(),b.lower()).ratio()

# ---------- load rows ----------
rows=[]
skipped=0
blank_section=0
for line in open(WORK+'/rows_all.tsv'):
    f=line.rstrip('\n').split('\t')
    if len(f)!=14: skipped+=1; continue
    shop,city,shop_ar,shop_en,stype,sec_ar,sec_en,ar,en,price,img,imgsz,usable,pack=f
    if not (sec_ar.strip() or sec_en.strip()): blank_section+=1
    rows.append(dict(shop=shop,city=city,shop_ar=shop_ar,shop_en=shop_en,stype=stype,
                     sec_ar=sec_ar,sec_en=sec_en,ar=ar,en=en,
                     price=float(price) if price else None,
                     img=img,imgsz=int(imgsz),usable=usable=='1',pack=pack=='1'))
# sort so the canonical spelling picked for each product does not depend on file order
rows.sort(key=lambda r:(r['shop'],r['sec_ar'],r['ar'],r['en'],r['img']))
print('rows',len(rows),'skipped',skipped,'rows with blank source section',blank_section)

# ---------- section assignment ----------
_cache={}
def ms(a,e):
    k=(a,e)
    v=_cache.get(k)
    if v is None:
        v=match_section(a,e); _cache[k]=v
    return v
sec_level=collections.Counter()
for r in rows:
    sid=ms(r['sec_ar'],r['sec_en'])
    if sid in ('misc','offers'):
        sid2=ms(r['ar'],r['en'])
        if sid2 not in ('misc','offers'):
            r['sec']=sid2; sec_level['item']+=1
        else:
            r['sec']='misc' if sid=='misc' else 'offers'; sec_level['unresolved']+=1
    else:
        r['sec']=sid; sec_level['section']+=1
print('section assigned from shop section:',sec_level['section'],
      ' from item name:',sec_level['item'],' unresolved:',sec_level['unresolved'])

# ---------- packaged ----------
for r in rows:
    if r['pack']:
        r['pkg']='size'
    elif SEC_PACK.get(r['sec'])==1 and not is_fresh(r['ar'],r['en']):
        r['pkg']='section'
    else:
        r['pkg']=''
cnt=collections.Counter(r['pkg'] for r in rows)
print('packaged by size token:',cnt['size'],' packaged by section:',cnt['section'],' not packaged:',cnt[''])

cand=[r for r in rows if r['pkg']]
cand_photo=[r for r in cand if r['usable']]
print('packaged rows:',len(cand),' with usable photo:',len(cand_photo))

# ---------- dedupe ----------
groups=collections.defaultdict(list)
for r in cand_photo:
    key=base_key(r['ar'])+'|'+','.join(sorted(size_tokens(r['ar'],r['en'])))
    groups[key].append(r)
print('distinct product keys:',len(groups))

# ---------- english resolution ----------
prods=[]
en_stats=collections.Counter()
flag_counts=collections.Counter()
flags_out=[]
for key,g in groups.items():
    valid=[r['en'].strip() for r in g if not en_is_junk(r['en'],r['ar'])]
    dominant=''
    if valid:
        c=collections.Counter(v.lower() for v in valid)
        top=c.most_common(1)[0][0]
        # keep the original casing of the most common variant
        dom_variants=collections.Counter(v for v in valid if v.lower()==top)
        dominant=dom_variants.most_common(1)[0][0]
    # canonical arabic name = most frequent spelling
    ar_name=collections.Counter(r['ar'] for r in g).most_common(1)[0][0]
    # best photo
    best=max(g,key=lambda r:r['imgsz'])
    # price hint: median of sane prices
    prices=[r['price'] for r in g if r['price'] and 0.5<=r['price']<=2000]
    price=round(statistics.median(prices),2) if prices else ''
    # section: most common
    sec=collections.Counter(r['sec'] for r in g).most_common(1)[0][0]
    if sec=='misc':
        # try item-name level once more on the canonical name
        s2=ms(ar_name,'')
        if s2!='misc': sec=s2
    shops=len({r['shop'] for r in g})
    # english status + flags for this product
    junk=sum(1 for r in g if en_is_junk(r['en'],r['ar']))
    if not dominant and not AR_CH.search(ar_name or '') and re.search(r'[A-Za-z]{3}', ar_name or ''):
        dominant=ar_name.strip()
        valid=[dominant]
    if dominant:
        en_name=dominant
        status='ok' if junk==0 else 'filled'
    else:
        en_name=''; status='blank'
    en_stats[status]+=1
    # contradiction flags
    reasons=[]
    ar_sizes=size_tokens(ar_name,'')
    en_sizes=size_tokens('',dominant) if dominant else []
    if ar_sizes and en_sizes:
        an=re.findall(r'\d+',ar_sizes[0]); bn=re.findall(r'\d+',en_sizes[0])
        if an and bn and an[0]!=bn[0]:
            reasons.append('size differs')
    if dominant:
        fa=flavor_set_ar(ar_name); fe=flavor_set_en(dominant)
        extra=fe-fa
        if fa and extra:
            reasons.append('flavour/type differs')
        # outlier english inside the group
        others=[r['en'] for r in g if not en_is_junk(r['en'],r['ar']) and r['en'].strip().lower()!=dominant.lower()]
        if others and max(similarity(o,dominant) for o in others[:12])<0.45:
            reasons.append('english outlier')
    if reasons:
        flag_counts[reasons[0]]+=1
        flags_out.append((ar_name,en_name,status,'; '.join(reasons),shops))
    prods.append(dict(key=key,name_ar=ar_name,name_en=en_name,en_status=status,sec=sec,
                      price=price,shops=shops,img=best['img'],imgsz=best['imgsz'],
                      flags='; '.join(reasons),rows=len(g),
                      size_stated=any(r['pkg']=='size' for r in g)))
print('english status:',dict(en_stats))
print('flag counts:',dict(flag_counts))
print('products:',len(prods))
sec_cnt=collections.Counter(p['sec'] for p in prods)
print('\nproducts per section:')
for sid,n in sec_cnt.most_common(): print(f'  {sid:12} {n:6}  {SEC_NAME[sid][0]}')
json.dump(prods,open(WORK+'/products.json','w'),ensure_ascii=False)
print('distinct sections used:',len(sec_cnt))

# ---------- write outputs ----------
import csv
out=OUT
import os; os.makedirs(out,exist_ok=True)
P=sorted(prods,key=lambda p:(p['sec'],p['name_ar']))
with open(out+'/products.csv','w',newline='',encoding='utf-8') as f:
    w=csv.writer(f)
    w.writerow(['product_id','name_ar','name_en','english_status','section_ar','section_en',
                'price_hint_egp','shops_with_it','size_stated','photo_file','photo_bytes','flags'])
    for i,p in enumerate(P,1):
        w.writerow([f'LIB-{i:06d}',p['name_ar'],p['name_en'],p['en_status'],
                    SEC_NAME[p['sec']][0],SEC_NAME[p['sec']][1],p['price'],p['shops'],
                    'yes' if p['size_stated'] else 'no',p['img'],p['imgsz'],p['flags']])
sec_count=collections.Counter(p['sec'] for p in P)
with open(out+'/sections.csv','w',newline='',encoding='utf-8') as f:
    w=csv.writer(f)
    w.writerow(['section_ar','section_en','products','shops_price_rows','size_stated_products'])
    for sid,n in sorted(sec_count.items(), key=lambda kv:(-kv[1],kv[0])):
        ss=sum(1 for p in P if p['sec']==sid and p['size_stated'])
        rows=sum(p['rows'] for p in P if p['sec']==sid)
        w.writerow([SEC_NAME[sid][0],SEC_NAME[sid][1],n,rows,ss])
with open(out+'/english_fixes.csv','w',newline='',encoding='utf-8') as f:
    w=csv.writer(f)
    w.writerow(['name_ar','name_en','status','flags','section_ar','shops'])
    for p in P:
        if p['en_status']!='ok' or p['flags']:
            w.writerow([p['name_ar'],p['name_en'],p['en_status'],p['flags'],SEC_NAME[p['sec']][0],p['shops']])
print('wrote csvs')
print('size_stated products:',sum(1 for p in P if p['size_stated']),'not stated:',sum(1 for p in P if not p['size_stated']))
print('products with flags:',sum(1 for p in P if p['flags']))
print('english blank:',sum(1 for p in P if p['en_status']=='blank'),'filled:',sum(1 for p in P if p['en_status']=='filled'))
# the hand-over wrote this to its author's own scratch path; in the repo it
# goes with the rest of the run's work
json.dump(P,open(WORK+'/products_sorted.json','w'),ensure_ascii=False)
