import { BrowserRouter, Routes, Route, Navigate } from 'react-router-dom';
import Layout from './components/Layout';
import Dashboard from './pages/Dashboard';
import NFTCollections from './pages/NFTCollections';
import NFTCollectionEdit from './pages/NFTCollectionEdit';
import NFTs from './pages/NFTs';
import NFTEdit from './pages/NFTEdit';
import TON from './pages/TON';
import TONSettings from './pages/TONSettings';
import './App.css';

function App() {
  return (
    <BrowserRouter>
      <Routes>
        <Route path="/admin" element={<Layout />}>
          <Route index element={<Dashboard />} />
          <Route path="nft-collections" element={<NFTCollections />} />
          <Route path="nft-collections/:address/edit" element={<NFTCollectionEdit />} />
          <Route path="nfts" element={<NFTs />} />
          <Route path="nfts/:address/edit" element={<NFTEdit />} />
          <Route path="ton" element={<TON />} />
          <Route path="ton-settings" element={<TONSettings />} />
        </Route>
        <Route path="/" element={<Navigate to="/admin" replace />} />
      </Routes>
    </BrowserRouter>
  );
}

export default App;
