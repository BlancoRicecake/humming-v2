import { StrictMode, useEffect, useRef, useState } from 'react'
import { createRoot } from 'react-dom/client'
import { Skeleton, SkulletProvider } from 'skullet/react'
import 'skullet/styles.css'
import { StillContext } from '../skills/stageshow/kit/reduced-motion'
import HumTrackDemo from './HumTrackDemo'
import { RotateCcw, AlertCircle, Music2, ArrowUpRight } from 'lucide-react'
import './style.css'

const SONGS = [ { title:'늦은 오후',style:'Calm',bpm:92,color:'#a3e635'}, {title:'집으로 가는 길',style:'Bounce',bpm:104,color:'#60a5fa'}, {title:'작은 시작',style:'Drive',bpm:118,color:'#f59e0b'} ]
function SongList(){return <div className="songs">{SONGS.map((song,i)=><div className="song" key={song.title}><div className="song-art" style={{'--art':song.color} as React.CSSProperties}><Music2 size={22}/></div><div className="song-info"><strong>{song.title}</strong><span>{song.style} · {song.bpm} BPM</span></div><span className="song-time">0:{[32,48,24][i]}</span></div>)}</div>}
function App(){
  const [tab,setTab]=useState<'stage'|'skullet'>('stage')
  const [replay,setReplay]=useState(0)
  const [loading,setLoading]=useState(false)
  const [error,setError]=useState(false)
  const [animation,setAnimation]=useState<'shimmer'|'pulse'|'none'>('shimmer')
  const timer=useRef<ReturnType<typeof setTimeout>>()
  useEffect(()=>()=>clearTimeout(timer.current),[])
  const load=()=>{clearTimeout(timer.current);setError(false);setLoading(true);timer.current=setTimeout(()=>setLoading(false),2200)}
  const fail=()=>{clearTimeout(timer.current);setLoading(false);setError(true)}
  return <main className="lab"><header className="lab-header"><a className="wordmark" href="/">HumTrack<span>UI 실험실</span></a><span className="local-tag">로컬 체험</span></header>
    <div className="intro"><h1>작은 변화가,<br/>음악을 더 쉽게.</h1><p>제품의 움직임과 기다리는 순간을 살펴보는 공간.<br/>버튼을 눌러 두 도구를 직접 비교해 보세요.</p></div>
    <div className="tabbar" role="tablist" aria-label="체험 도구"><button id="stage-tab" role="tab" aria-selected={tab==='stage'} aria-controls="stage-panel" onClick={()=>setTab('stage')}>StageShow <span>제품 데모</span></button><button id="skullet-tab" role="tab" aria-selected={tab==='skullet'} aria-controls="skullet-panel" onClick={()=>setTab('skullet')}>Skullet <span>로딩 경험</span></button></div>
    {tab==='stage'?<section id="stage-panel" role="tabpanel" aria-labelledby="stage-tab"><div className="panel-top"><div><h2>허밍 한 조각이 곡이 되는 순간</h2><p>허밍 → 악기 멜로디 → 반주 → 저장</p></div><button className="quiet-btn" onClick={()=>setReplay(x=>x+1)}><RotateCcw size={15}/>다시 보기</button></div><div className="demo-host"><HumTrackDemo key={replay}/></div><p className="caption">소개용 애니메이션입니다. 예시 데이터로 동작하며 녹음·분석은 실행하지 않습니다.</p></section>:<section id="skullet-panel" role="tabpanel" aria-labelledby="skullet-tab"><div className="panel-top"><div><h2>기다리는 동안에도, 같은 자리</h2><p>실제 목록을 측정해 만드는 로딩 자리 표시자</p></div></div><div className="skeleton-workspace"><div className="library"><div className="library-title"><h3>내 곡</h3><span>3개의 아이디어</span></div><SkulletProvider mode="dark" theme={{dark:{base:'#252525',highlight:'#353535'},animation,radius:'6px',speed:'slow'}}><Skeleton loading={loading} label="예시 곡 목록을 불러오는 중" error={error?<div className="error" role="alert"><AlertCircle size={20}/><strong>곡 목록을 불러오지 못했어요</strong><p>저장한 곡은 그대로 있어요.</p><button onClick={load}>다시 시도</button></div>:undefined}><SongList/></Skeleton></SkulletProvider><div className="library-foot" role="status">{loading?'곡을 불러오고 있어요':error?'다시 시도할 수 있어요':'모든 곡이 준비됐어요'}</div></div><div className="try-controls"><label htmlFor="motion">로딩 효과</label><select id="motion" value={animation} onChange={e=>setAnimation(e.target.value as typeof animation)}><option value="shimmer">은은한 빛</option><option value="pulse">천천히 숨쉬기</option><option value="none">움직임 없음</option></select><button className="primary-btn" onClick={load}>로딩 체험하기</button><button className="quiet-btn" onClick={fail}>실패 상태 보기</button><p>약 2초 뒤 목록이 나타납니다.<br/>실제 서버에 연결하지 않습니다.</p></div></div></section>}
    <footer className="lab-footer"><span>실험용 · 실제 제품에 반영되지 않음</span><a href="https://github.com/educlopez/ui-craft" target="_blank" rel="noreferrer">UI Craft도 알아보기<ArrowUpRight size={14}/></a></footer>
  </main>
}
const params=new URLSearchParams(location.search)
createRoot(document.getElementById('root')!).render(<StrictMode>{params.has('capture')?<StillContext.Provider value={params.has('still')}><HumTrackDemo/></StillContext.Provider>:<App/>}</StrictMode>)
