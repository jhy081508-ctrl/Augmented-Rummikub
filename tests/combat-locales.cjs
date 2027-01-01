const {fixture,read}=require('../scripts/fixture.cjs'),fs=require('fs')
const mod=read('src/shared/Locale.luau')
const langs=Array.from(mod.matchAll(/^\["([a-z-]+)"\]=/gm),m=>m[1])
if(new Set(langs).size!==45)throw Error('Expected 45 translations')
const texts=new Set('증강 발동|콜라보 발동|초월 발동|매치 우승|야간 경비원 · 봇|1명 적중  ·  총 +4장  ·  암흑|공격 3장 → 1장|중복패 적중 +1장|중복패 +1장|분노 폭발! 조커 +2|황금 갑옷 +3G|선택 반납 · 손패 -2장|봉인 +2장|반전 3장 · 전원 2턴 봉인 · 변환 +3 · 반납 +2|병사 +1  ·  총 5명|그림자 병사 2명|기 3 / 3|방어 3회|적중 1/2|7 제출 2/2|검무 2/3|시도 2/3|기록 12 · 적중 1/2|1장 반전|4장 제출 · 2점|3장 남기기|공격 발동! (+3장 시도)|반자유 변환권 +2 지급|조커 3장|손패 2장 반전!|조커화 +3|다음 당첨 25%|혼돈의 바람! 손패 3장 강제 교체|신의 주사위: 5|기적의 주사위 3 → 변환권 +2|지하 금고 2단계 개방 +3G|5단계 완성|남는 조커 1장 → 숫자패|첫 번째 종 · 1/2|직접 공격 봉쇄 3회|황금알 부화! +3G|3연속 +1G · 전원 4장 · 반납 +2 · 자유 변환 +1|전원 3장 공격 · 반납권 +2|술식 해체 · 6장 반환 · 세계참 해금|이어진 패 3곳 절단!|레벨 업! Lv.3 · 자유 변환 +1|하암… 다음 확률 50%|적힌 숫자는 12!|2/8문|숫자 미러 (3 → 7)|1 → 2 연결!|무하한 주술 방어|5장 탐색|3장 공격|판 3 승리! +2승점|병사 +3 · 총 12명|분노 4/5|영역 전개 · 무량공처|밤가이 · 일격|초월 각성|프리즘 완성|기어 5 · 네 조합 확장 · 해방의 드럼 해금|반납권 +1 · 조커 2장 · 전원 +3'.split('|'))
for(const file of [...fs.readdirSync('src/server').map(f=>'src/server/'+f),...['Cues','Casts','Controller','Scene','Preview'].map(f=>'src/client/Activation/'+f+'.luau')]){
 if(!file.endsWith('.luau'))continue
 for(const line of read(file).split('\n')){
 if(file.includes('server')&&!/text\s*=|say\(|out\.A|out\.C/.test(line))continue
 for(let m of line.matchAll(/"([^"]*[가-힣][^"]*)"/g)){
 const s=m[1];const end=line.slice(m.index+m[0].length).trimStart()
 if(end.startsWith('..')||line.slice(0,m.index).trimEnd().endsWith('..'))continue
 if(s.trim()===s&&!s.includes('%')&&!s.includes('\\')&&s.length>1)texts.add(s)
 }
 }
}
for(const line of read('src/client/Game.client.luau').split('\n')){
 if(!/local titles=\{|local hints=\{|hint=|K.pendingSpecial then "/.test(line))continue
 for(const [,s] of line.matchAll(/"([^"]*[가-힣][^"]*)"/g)) if(s.trim()===s)texts.add(s)
}
const all=[...texts]
for(const name of fs.readdirSync('src/server').filter(n=>n.endsWith('.luau'))){
 for(const [,err] of read('src/server/'+name).matchAll(/return (?:nil, *|false, *)?"([^"\n]+[가-힣][^"\n]*\.)"/g))all.push(err)
}
const code='local L=(function()\n'+mod+'\nend)()\nlocal texts={'+all.map(s=>JSON.stringify(s)).join(',')+'}\nlocal cues=require("./src/client/Activation/Cues")\nfor _,l in ipairs({'+langs.map(x=>JSON.stringify(x)).join(',')+'}) do\n'+String.raw`for _,job in ipairs({
{mode="attack",id="C051",targets={{amount=4}}},
{mode="attack",targets={{amount=0}}},
{mode="reverse",credits=1,targets={{count=12}}},
{mode="charge",dodge=4,jokers=1},
{mode="charge"},
{mode="attack",soldiers=4,free=2,targets={{amount=10},{amount=5}}},
{mode="reverse",domain=true,targets={{count=12}}}
}) do local v=L.resolve(cues.result(job),l) assert(not v:find("[\234-\237]"),v) end
for _,name in ipairs({"루나","단추","호두","야간 경비원"}) do
 local v=L.resolve("봇 · "..name,l)
 assert(not v:find("[\234-\237]"),v)
end
for _,n in ipairs({0,1,2,13,100}) do
 for _,s in ipairs({n.."명 적중 · 총 +"..n.."장 · 암흑","중복패 적중 +"..n.."장","공격 "..n.."장 → 1장"}) do
  local v=L.resolve(s,l)
  assert(v:find(tostring(n),1,true) and not v:find("[\234-\237]"),v)
  assert(L.resolve(s,"ko")==s)
 end
end
for i,s in ipairs(texts) do local v=L.resolve(s,l) if v:find("[\234-\237]") then print(i,v) end end end
`
let misses=new Map()
for(let s of fixture(code).trim().split('\n').filter(Boolean)){let [i,v]=s.split('\t');if(!misses.has(i))misses.set(i,[all[i-1],v])}
console.log(all.length,langs.length,Array.from(misses.values()))
if(misses.size) process.exitCode=1
