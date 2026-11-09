import { Mic, Piano, Plus, Check, Save, Music2, Headphones, RotateCcw } from 'lucide-react'
import { Badge, Button, Stage, Window, type Act } from '../skills/stageshow/kit'
import './scene.css'

type Scene = { notes: boolean; backing: boolean; saved: boolean }
const initial: Scene = { notes: false, backing: false, saved: false }
async function script(a: Act<Scene>) {
  await a.wait(700)
  await a.move('convert'); await a.click('convert')
  a.mark('melody'); await a.set({ notes: true }); await a.wait(1300)
  await a.move('backing'); await a.click('backing')
  a.mark('backing'); await a.set({ backing: true }); await a.wait(1500)
  await a.move('save'); await a.click('save')
  a.mark('saved'); await a.set({ saved: true }); await a.wait(2300)
  await a.move('new'); await a.click('new')
  a.mark('new-song'); await a.set(initial); await a.wait(600)
  await a.move(a.layout==='compact'?{x:290,y:340}:{x:650,y:390})
}
const NOTES = [[3,56,12],[17,35,9],[28,42,13],[43,24,9],[55,35,17],[75,56,17]]

export default function HumTrackDemo() {
  return <Stage<Scene> width={760} height={440} compact={{ below: 700, width: 358, height: 358 }} theme="dark" accent="#a3e635" initial={initial} poster={{notes:true,backing:true,saved:true}} script={script} cursor={{at:{wide:{x:650,y:390},compact:{x:290,y:340}}}} className="ht-demo" tokens={{'--ss-canvas':'#0e0e0e','--ss-surface':'#161616','--ss-chrome':'#1e1e1e','--ss-raised':'#262626','--ss-text-strong':'#fafafa','--ss-text':'#a1a1aa','--ss-line':'#2a2a2a','--ss-accent-text':'#0e0e0e'}}>
    {(s,_rect,layout)=><Window title="HumTrack" lights="grey" className="ht-window">
      <div className="ht-body">
        <header className="ht-heading"><div><div className="ht-title">나의 첫 멜로디</div><div className="ht-meta">92 BPM · C major</div></div><Badge tone="neutral">8초 아이디어</Badge></header>
        {layout==='wide'&&<><div className="ht-lane-head"><span><Mic size={14}/> 내 허밍</span><span>0:08</span></div>
        <div className="ht-wave" aria-label="예시 허밍 파형">{Array.from({length:84},(_,i)=><i key={i} style={{height:8+Math.abs(Math.sin(i*1.7)*Math.cos(i*.27))*38}}/>)}</div></>}
        {layout==='compact'&&<div className="ht-source"><Mic size={12}/><span>내 허밍</span><div>{Array.from({length:26},(_,i)=><i key={i} style={{height:4+Math.abs(Math.sin(i*1.7))*10}}/>)}</div></div>}
        <div className="ht-lane-head"><span><Piano size={14}/> 멜로디</span><span>Piano 1</span></div>
        <div className="ht-roll" data-on={s.notes||undefined}><div className="ht-grid"/>{NOTES.map(([x,y,w],i)=><i key={i} className="ht-note" style={{left:`${x}%`,top:layout==='compact'?y*.5:y,width:`${w}%`,opacity:s.notes?1:0}}/>)}<span className="ht-empty" style={{opacity:s.notes?0:1}}>내 목소리에서 시작해요</span></div>
        <div className="ht-lane-head"><span><Headphones size={14}/> 반주</span><span>Calm</span></div>
        <div className="ht-backing" data-on={s.backing||undefined}>{Array.from({length:12},(_,i)=><i key={i} style={{opacity:s.backing?1:.14,height:i%3===0?19:9}}/>)}</div>
        <div className="ht-actions"><Button data-target="convert" icon={<Music2 size={14}/>} variant={s.notes?'secondary':'primary'}>악기로 바꾸기</Button><Button data-target="backing" icon={<Plus size={14}/>} variant={s.notes&&!s.backing?'primary':'secondary'}>반주 붙이기</Button></div>
        <footer className="ht-footer"><Button data-target="new" icon={<RotateCcw size={14}/>} variant="ghost">새 곡</Button><Button data-target="save" variant={s.backing?'primary':'secondary'} aria-label={s.saved?'저장했어요':'내 곡 저장'} icon={<span className="ht-save-icon" data-saved={s.saved||undefined}><Save size={14} style={{opacity:s.saved?0:1}}/><Check size={14} style={{opacity:s.saved?1:0}}/></span>}><span className="ht-save-label" data-saved={s.saved||undefined}><span style={{opacity:s.saved?0:1}}>내 곡 저장</span><span style={{opacity:s.saved?1:0}}>저장했어요</span></span></Button></footer>
      </div>
    </Window>}
  </Stage>
}
