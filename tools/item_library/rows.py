import json,glob,collections,re,os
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

img_size={}
with open(WORK+'/img_sizes.tsv') as f:
    for line in f:
        p=line.rstrip('\n').split('\t')
        if len(p)==2 and p[0]: img_size[p[0]]=int(p[1])
PLACEHOLDER='cbcc5cbb9bf6cc84.webp'

shops=json.load(open(WORK+'/shops_classified.json'))
typ={s['key']:s['type'] for s in shops}
sel={s['key'] for s in shops if s['type'] in {'grocery','dairy','roastery','snacks','frozen','household'}}

AR_UNITS=r'(?:كجم|كيلو\s*جرام|كيلوجرام|كيلو|جرام|جم|جرامات|مللي\s*لتر|مل|لتر|لترات|سى\s*سى|سي\s*سي|ملي|كيس|اكياس|أكياس|كوب|اكواب|قرص|اقراص|عدد|قطعه|قطعة|قطع|حبه|حبة|حبات|عبوه|عبوة|علبه|علبة|علب|برطمان|زجاجه|زجاجة|قنينه|قنينة|باكت|باكيت|باكو|شريط|صندوق|كرتونه|كرتونة|رول|لفه|لفة|دستة|دست|وحدات|وحدة|شكارة|شنطة|معلقة|ملعقة|مقدار)'
AR_NUM=r'(\d+(?:[.,]\d+)?|\d+/\d+|[٠-٩]+|نصف|ربع|ثلث)'
PACK_AR=re.compile(AR_NUM+r'\s*'+AR_UNITS)
PACK_AR_BARE=re.compile(r'(?:^|\s)(?:كيلو|لتر|كجم|جرام)(?:\s|$)')
PACK_MULT=re.compile(r'\d+\s*(?:×|x|X|\*)\s*\d+')
EN_UNIT=r'(?:kg|kgs|g|gm|gms|gr|grm|ml|l|lt|ltr|ltrs|oz|pcs|pc|pack|packs|sachet|tablets?|caps?|roll|sheets?|pouch|tin|jar|bottle)'
PACK_EN=re.compile(r'\d+(?:[.,]\d+)?\s*'+EN_UNIT+r'\b', re.I)
PACK_EN2=re.compile(r'\b(?:pack\s+of\s+\d+|\d+\s*(?:x|×)\s*\d+|\d+\s*-?\s*pack)\b', re.I)

def is_packaged(ar,en):
    a=ar or ''; e=en or ''
    if PACK_AR.search(a) or PACK_MULT.search(a) or PACK_AR_BARE.search(a): return True
    if PACK_EN.search(e) or PACK_EN2.search(e): return True
    return False

out=open(WORK+'/rows_all.tsv','w')
n=0; pack=0; packphoto=0; nophoto=0
for p in glob.glob(DATA+'/stores_catalog/stores/*/*.json'):
    d=json.load(open(p))
    if d['key'] not in sel: continue
    t=typ[d['key']]
    for c in d['categories']:
        sec_ar=re.sub(r'[\r\n\t]+',' ',(c.get('name_ar') or '')).strip()
        sec_en=re.sub(r'[\r\n\t]+',' ',(c.get('name_en') or '')).strip()
        for it in c.get('items') or []:
            ar=re.sub(r'[\r\n\t]+',' ',(it.get('name_ar') or '')).strip()
            en=re.sub(r'[\r\n\t]+',' ',(it.get('name_en') or '')).strip()
            price=it.get('price')
            im=(it.get('image') or '').strip()
            h=os.path.basename(im) if im else ''
            sz=img_size.get(h,0) if h else 0
            usable = bool(h) and h!=PLACEHOLDER and sz>=2000
            pk = is_packaged(ar,en)
            n+=1
            if pk:
                pack+=1
                if usable: packphoto+=1
                else: nophoto+=1
            out.write('\t'.join([d['key'],d['city'],d['name_ar'],d.get('name_en') or '',t,sec_ar,sec_en,
                                 ar.replace('\t',' '),en.replace('\t',' '),
                                 str(price if price is not None else ''),
                                 h,str(sz),'1' if usable else '0','1' if pk else '0'])+'\n')
out.close()
print('rows in selected shops',n)
print('packaged',pack,'packaged with usable photo',packphoto,'packaged no usable photo',nophoto)
