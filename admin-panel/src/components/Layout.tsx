import { Link, Outlet, useLocation } from 'react-router-dom';

export default function Layout() {
  const location = useLocation();

  const isActive = (path: string) => location.pathname === path;

  return (
    <div className="min-h-screen bg-gray-100">
      {/* Sidebar */}
      <div className="fixed left-0 top-0 h-full w-64 bg-gray-800 text-white">
        <div className="p-6">
          <h1 className="text-2xl font-bold mb-8">Admin Panel</h1>
          <nav>
            <ul className="space-y-2">
              <li>
                <Link
                  to="/admin"
                  className={`block px-4 py-2 rounded ${
                    isActive('/admin') ? 'bg-gray-700' : 'hover:bg-gray-700'
                  }`}
                >
                  Dashboard
                </Link>
              </li>
              <li>
                <Link
                  to="/admin/nft-collections"
                  className={`block px-4 py-2 rounded ${
                    isActive('/admin/nft-collections') ? 'bg-gray-700' : 'hover:bg-gray-700'
                  }`}
                >
                  NFT Коллекции
                </Link>
              </li>
              <li>
                <Link
                  to="/admin/nfts"
                  className={`block px-4 py-2 rounded ${
                    isActive('/admin/nfts') ? 'bg-gray-700' : 'hover:bg-gray-700'
                  }`}
                >
                  NFT Токены
                </Link>
              </li>
              <li>
                <Link
                  to="/admin/ton"
                  className={`block px-4 py-2 rounded ${
                    isActive('/admin/ton') ? 'bg-gray-700' : 'hover:bg-gray-700'
                  }`}
                >
                  TON Управление
                </Link>
              </li>
              <li>
                <Link
                  to="/admin/ton-settings"
                  className={`block px-4 py-2 rounded ${
                    isActive('/admin/ton-settings') ? 'bg-gray-700' : 'hover:bg-gray-700'
                  }`}
                >
                  Настройки TON
                </Link>
              </li>
            </ul>
          </nav>
        </div>
      </div>

      {/* Main Content */}
      <div className="ml-64">
        <Outlet />
      </div>
    </div>
  );
}

