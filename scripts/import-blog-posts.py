"""Convert Cédric Beust's TestNG blog posts to AsciiDoc pages under src/main/blog.

Usage: python3 scripts/import-blog-posts.py <blog-astro>/src/content/posts <list of post files> src/main/blog

The source is https://github.com/cbeust/blog-astro. Reader comments in the front matter are
left out on purpose. The images of cbeust/beust-com named in blog-images.txt are downloaded
separately into src/main/blog/images. class-level-injection.adoc has one hand fix after the
conversion (a quoted code block that pandoc cannot convert).
"""
import sys, os, re, yaml, subprocess, datetime, urllib.request, collections
src, listfile, out = sys.argv[1], sys.argv[2], sys.argv[3]
files = [l.strip() for l in open(listfile) if l.strip()]
os.makedirs(os.path.join(out, 'images'), exist_ok=True)
posts = []
for f in files:
    t = open(os.path.join(src, f), encoding='utf-8').read()
    m = re.match(r'---\n(.*?)\n---\n(.*)', t, re.S)
    fm = yaml.safe_load(m.group(1)); posts.append((fm, m.group(2)))
slugs = {fm['slug'] for fm, _ in posts}
RAW = 'https://raw.githubusercontent.com/cbeust/beust-com/master/'
images = set()
def fix_links(body):
    def post(mo):
        s = mo.group(2).strip('/')
        return mo.group(1) + (f'{s}.html' if s in slugs else f'https://beust.com/posts/{s}/') + ')'
    body = re.sub(r'(\]\()(?:https?://(?:www\.)?beust\.com)?/posts/([^)#\s]+)\)', post, body)
    def img(mo):
        path = mo.group(1); images.add(path)
        return 'images/' + os.path.basename(path)
    body = re.sub(re.escape(RAW) + r'([^)\s"]+)', img, body)
    body = re.sub(r'\]\(/(pics/[^)\s"]+)', lambda mo: '](' + img(mo), body)
    return body
def esc(s): return s.replace('\n', ' ').strip()
index = collections.OrderedDict()
for fm, body in sorted(posts, key=lambda p: str(p[0]['date'])):
    slug = fm['slug']; title = esc(re.sub(r'\s+', ' ', str(fm['title'])))
    date = str(fm['date'])[:10]
    adoc = subprocess.run(['pandoc', '-f', 'gfm', '-t', 'asciidoc', '--wrap=none'],
                          input=fix_links(body), capture_output=True, text=True, check=True).stdout
    head = f"""= {title}
Cédric Beust
{date}
:page-original: https://beust.com/posts/{slug}/
:nofooter:

[NOTE]
====
Written by Cédric Beust and first published on {date} on https://beust.com/posts/{slug}/[his blog]. Reproduced with permission of the author, who keeps the copyright: this page is not under the Apache 2.0 license of the rest of this site. Reader comments are not included.

This is a historical article. Some of the APIs or options it shows no longer exist: see the link:../index.html[current documentation].
====

link:index.html[All articles]

"""
    open(os.path.join(out, f'{slug}.adoc'), 'w', encoding='utf-8').write(head + adoc)
    index.setdefault(date[:4], []).append((date, slug, title))
lines = ["= Cédric Beust's TestNG articles", ':nofooter:', '',
 'Cédric Beust created TestNG in 2004. From 2004 to 2012 he wrote about its design and its releases on his blog, https://beust.com/tags/testng/[beust.com]. This page keeps a copy of those articles, without reader comments, reproduced with his permission. The articles stay under his copyright, not under the Apache 2.0 license of the rest of this site.', '',
 'They are historical: some show APIs that TestNG has since removed. The link:../index.html[current documentation] describes TestNG as it is today.', '']
for y in sorted(index, reverse=True):
    lines += [f'== {y}', '']
    for date, slug, title in sorted(index[y], reverse=True):
        lines.append(f'* {date}: link:{slug}.html[{title}]')
    lines.append('')
open(os.path.join(out, 'index.adoc'), 'w', encoding='utf-8').write('\n'.join(lines))
open(os.path.join(out, '..', 'blog-images.txt'), 'w').write('\n'.join(sorted(images)))
print(len(posts), 'posts', len(images), 'images')
