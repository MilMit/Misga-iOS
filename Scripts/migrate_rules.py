"""Reproduce the baseline rule pack from the retained upstream source."""
import json
import pathlib
import re

root = pathlib.Path(__file__).resolve().parents[1]
source = next((root / 'Upstream').rglob('PredefinedRules.kt')).read_text()
names = """سرشماره‌های پیامکی
تلفن ثابت تهران
عبارت لغو اشتراک
تخفیف و حراج
قرعه‌کشی و جایزه
وام و سرمایه‌گذاری
ابلاغیه همراه پیوند
تخفیف ماهانه
عنوان مذهبی
تخفیف مکالمه
اینترنت هدیه
سیم‌کارت اعتباری
تبدیل به دائمی
ثبت‌نام رایگان
آکادمی همراه اول
حراج آنلاین
شرکت در حراج
روش فعال‌سازی
پیش‌بینی
پیوند شبکه اجتماعی
خرید از اپلیکیشن
پیوند کوتاه
بسته تخفیفی
فعال‌سازی
شماره رند
پیوند کمپین
ماراتن ایرانسل
پیوند نامبرلند""".splitlines()
names += ['کد ورود و تأیید', 'رمز بانکی', 'ساختار کد ورود', 'مهلت استفاده', 'بازپرداخت سفارش', 'اطلاع مرسوله']
rules = []
for block in re.split(r'^            FilterRule\($', source, flags=re.M)[1:]:
    fields = dict(re.findall(r'^                (\w+) = (.+?)(?:,)?$', block, re.M))
    number = abs(int(fields['id']))
    allow = number > 100
    category = ('otp' if number <= 103 else 'delivery' if number == 106 else 'transaction') if allow else ('scam' if number == 7 else 'promotion')
    score = 15 if number in (1, 2, 9, 12, 18, 19, 20, 21, 22, 24, 25, 28) else 40 if number in (3, 5, 7, 11, 26) else 55
    rules.append(dict(id=str(-number), name=json.loads(fields['name']), nameFA=names[number-1 if number < 100 else number-101+28],
                      description=json.loads(fields['description']), pattern=json.loads(fields['pattern']), kind='regex',
                      target='sender' if number <= 2 else 'body', category=category, action='allow' if allow else 'promotion',
                      list='allow' if allow else 'block', priority=0, confidence=100 if allow else score, enabled=True,
                      source='mirarr-app/Misga', revision='3b7cbe95f3413026fb8ccd15d28f548cf15cab19', schema=1,
                      created='2026-12-10', updated='2026-12-21'))
assert len(rules) == 34
(root / 'Rules/Misga-Rules.json').write_text(json.dumps(dict(schema=1, version='1.0.0', rules=rules), ensure_ascii=False, indent=2) + '\n')
# Supplement the upstream catalogue with compound signals specific to iOS defaults.
additions = [
    ('housing', 'Property listing', 'آگهی ملک', r'(پیش\s*فروش|فروش ویژه)\s*(آپارتمان|واحد مسکونی)', 'promotion', 60),
    ('education', 'Course enrolment', 'تبلیغ دوره', r'ثبت\s*نام.{0,32}(دوره آموزشی|کلاس کنکور).{0,40}(تخفیف|ظرفیت محدود)', 'promotion', 75),
    ('insurance', 'Insurance offer', 'پیشنهاد بیمه', r'بیمه.{0,24}(فروش ویژه|تخفیف ویژه|اقساط بدون پیش)', 'promotion', 65),
    ('betting', 'Betting promotion', 'تبلیغ شرط‌بندی', r'(شرط\s*بندی|کازینو).{0,40}(بونوس|ثبت\s*نام|جایزه)', 'spam', 85),
    ('subscription', 'Paid subscription offer', 'پیشنهاد عضویت پولی', r'(عضویت|اشتراک).{0,30}(روزانه|هفتگی).{0,18}(تومان|ریال).{0,40}(ارسال|فعال)', 'promotion', 65),
    ('parcel', 'Parcel fee demand', 'درخواست هزینه مرسوله', r'مرسوله.{0,60}(هزینه|پرداخت).{0,60}https?://', 'scam', 45),
    ('bank', 'Account suspension link', 'پیوند مسدودی حساب', r'(مسدود|تعلیق).{0,35}(کارت|حساب).{0,60}https?://', 'scam', 60),
    ('benefit', 'Benefit payment link', 'پیوند واریز یارانه', r'(یارانه|سهام عدالت).{0,45}(دریافت فوری|ثبت اطلاعات کارت).{0,60}https?://', 'scam', 65),
    ('latin', 'Persian in Latin script', 'تبلیغ فینگلیش', r'(takhfif|haraj).{0,30}(vizhe|forush|darsad)', 'promotion', 55),
]
for key, name, fa, pattern, category, score in additions:
    rule = dict(rules[3], id='ios.' + key, source='Misga-iOS', revision='1', name=name, nameFA=fa, description=name,
                pattern=pattern, target='body', category=category, action='junk' if category != 'promotion' else 'promotion',
                confidence=score, created='2026-12-21')
    rules.append(rule)
(root / 'Rules/Misga-Rules.json').write_text(json.dumps(dict(schema=1, version='1.0.0', rules=rules), ensure_ascii=False, indent=2) + '\n')
